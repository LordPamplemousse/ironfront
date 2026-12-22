class_name Net
extends Node
## Jeu en ligne de 2 à 4 joueurs, par échange des commandes (« lockstep » avec délai).
## En IP / LAN, l'hôte relaie les paquets de chaque invité vers les autres.
##
## La simulation est déterministe (phase 0) : chaque joueur n'envoie que ses
## commandes, image par image. Les deux PC calculent exactement le même
## combat. Les commandes locales sont jouées avec quelques images de retard
## (NET_DELAY), le temps qu'elles arrivent chez l'autre ; si celles de
## l'adversaire manquent, la simulation attend.
##
## Deux transports : ENet (connexion directe par IP, port 7777) et Steam
## (salon d'amis et paquets P2P, AppID 480 « Spacewar »), si l'extension
## GodotSteam est présente. Le reste du code ne voit pas la différence.

signal connected
signal disconnected(reason: String)
signal message(msg: Array)

const PORT := 7777
const LAN_PORT := 7778 # annonces des parties sur le réseau local
const VERSION := 36 # protocole : les deux jeux doivent avoir le même
const STEAM_APP_ID := 480
const TIMEOUT := 15.0

var transport := "" # "", "enet", "steam"
var is_host := false
var me := 0 # 0 = hôte, 1..3 = invités (index du mecha)
const MAX_PLAYERS := 5
var n_players := 1 # joueurs connectés (hôte compris)
var in_match := false # l'hôte refuse les nouveaux venus pendant un match
var _peer_idx := {} # hôte ENet : identifiant de pair -> index du joueur
var status := "" # texte affiché dans le menu
var link_ok := false # liaison établie (bonjour échangé)
var rtt := 0.0 # aller-retour en secondes
var _rtts := {} # hôte : aller-retour lissé de chaque invité
var _rtts_rep := {} # hôte : ping annoncé par chaque invité


## Hôte : le délai doit couvrir le joueur le plus loin.
func _update_rtt() -> void:
	rtt = 0.0
	for k in _rtts:
		if _peer_idx.has(k) or transport == "steam":
			rtt = maxf(rtt, float(_rtts[k]))
	for k in _rtts_rep:
		if _peer_idx.has(k) or transport == "steam":
			rtt = maxf(rtt, float(_rtts_rep[k]))
var _since_rx := 0.0
var _ping_t := 0.0

# ENet
var _enet: ENetMultiplayerPeer

# LAN : l'hôte s'annonce, les autres écoutent et listent les parties
var scanning := false
var lan_games := {} # ip -> {"name": nom, "t": dernière annonce (ms)}
var _beacon: PacketPeerUDP
var _beacon_t := 0.0
var _listen: PacketPeerUDP

# Steam (via l'extension GodotSteam, appelée dynamiquement : le jeu
# fonctionne aussi sans elle)
var steam: Object = null
var steam_ok := false
var steam_name := ""
var lobby_id := 0
var peer_steam_id := 0

# Lockstep
var delay := 4
var match_id := 0
var frames := [] # par joueur : tick -> commandes
var acks := [] # acks[i] = dernière image contiguë reçue du joueur i
var their_acks := [] # their_acks[j] = tableau acks vu par le joueur j
var local_input: PlayerInput
var hashes := []
var desync_tick := -1
# Tests : mauvaise connexion simulée (retard en ms, perte de paquets non fiables)
var sim_lag_ms := 0
var sim_loss := 0.0
var sim_mtu := 0 # tests : paquets non fiables plus gros perdus (VPN)
var _outbox := [] # [heure d'envoi, données, fiable]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Steam ne démarre qu'au menu MULTIJOUEUR (ou depuis une invitation) :
	# démarré au lancement, Steam Input prend les manettes avec le profil de
	# Spacewar et le jeu ne les voit plus correctement.
	if "+connect_lobby" in OS.get_cmdline_args():
		init_steam()


var steam_tried := false


## Steam ne démarre qu'à l'entrée du menu multijoueur : en solo ou en écran
## scindé, le jeu ne dépend jamais de Steam.
func init_steam() -> void:
	if steam_tried:
		return
	steam_tried = true
	_init_steam()


# ================================================================ Steam

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	steam = Engine.get_singleton("Steam")
	OS.set_environment("SteamAppId", str(STEAM_APP_ID))
	OS.set_environment("SteamGameId", str(STEAM_APP_ID))
	# client Steam absent : on n'insiste pas (évite toute attente au démarrage)
	if steam.has_method("isSteamRunning") and not steam.isSteamRunning():
		return
	var ok := false
	var r = null
	if steam.has_method("loggedOn") and steam.loggedOn():
		r = true # déjà démarré par l'extension au lancement du jeu
	elif steam.has_method("steamInitEx"):
		r = steam.steamInitEx(STEAM_APP_ID)
	elif steam.has_method("steamInit"):
		r = steam.steamInit()
	match typeof(r):
		TYPE_BOOL: ok = r
		TYPE_DICTIONARY:
			# steamInitEx : status 0 = OK ; ancien steamInit : status 1 = OK
			var st: int = int(r.get("status", -1))
			ok = st == 0 if steam.has_method("steamInitEx") else st == 1
	if ok and steam.has_method("loggedOn"):
		ok = steam.loggedOn()
	steam_ok = ok
	if not ok:
		return
	steam_name = str(steam.getPersonaName())
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	steam.connect("join_requested", _on_join_requested)
	steam.connect("lobby_chat_update", _on_lobby_chat_update)
	steam.connect("p2p_session_request", _on_p2p_session_request)
	# Lancé depuis une invitation Steam : « +connect_lobby <id> »
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "+connect_lobby" and i + 1 < args.size():
			call_deferred("steam_join", int(args[i + 1]))


func steam_host() -> void:
	close()
	transport = "steam"
	is_host = true
	me = 0
	status = "CREATION DU SALON STEAM..."
	n_players = 1
	_peer_idx.clear()
	in_match = false
	steam.createLobby(1, MAX_PLAYERS) # 1 = amis seulement


func steam_invite() -> void:
	if steam_ok and lobby_id != 0:
		steam.activateGameOverlayInviteDialog(lobby_id)


## L'overlay Steam est-il disponible ? (sinon : liste d'amis dans le jeu)
func overlay_ok() -> bool:
	return steam_ok and steam.has_method("isOverlayEnabled") and steam.isOverlayEnabled()


var _friends_cache := []
var _friends_t := -100.0


## Amis Steam en ligne : [[id, nom], ...], rafraîchi toutes les 2 s.
func steam_friends() -> Array:
	if not steam_ok:
		return []
	var now := Time.get_ticks_msec() / 1000.0
	if now - _friends_t < 2.0:
		return _friends_cache
	_friends_t = now
	var out := []
	var n: int = steam.getFriendCount(4) # 4 = amis « immédiats »
	for i in mini(n, 200):
		var fid: int = steam.getFriendByIndex(i, 4)
		if int(steam.getFriendPersonaState(fid)) != 0: # 0 = hors ligne
			out.append([fid, str(steam.getFriendPersonaName(fid))])
	out.sort_custom(func(a, b): return str(a[1]).nocasecmp_to(str(b[1])) < 0)
	_friends_cache = out
	return out


func steam_invite_friend(fid: int) -> void:
	if steam_ok and lobby_id != 0:
		steam.inviteUserToLobby(lobby_id, fid)


func steam_join(id: int) -> void:
	close()
	transport = "steam"
	is_host = false
	me = 1
	status = "CONNEXION AU SALON STEAM..."
	steam.joinLobby(id)


func _on_lobby_created(result: int, id: int) -> void:
	if transport != "steam":
		return
	if result != 1:
		status = "ECHEC DE CREATION DU SALON (%d)" % result
		return
	lobby_id = id
	steam.setLobbyJoinable(id, true)
	status = "SALON CREE : INVITEZ VOS AMIS (JUSQU'A %d)" % (MAX_PLAYERS - 1)
	steam_invite()


func _on_join_requested(id: int, _friend: int) -> void:
	# L'ami a cliqué « Rejoindre la partie » (ou accepté l'invitation)
	steam_join(id)
	emit_signal("message", ["steam_joining"])


func _on_lobby_joined(id: int, _perm: int, _locked: bool, response: int) -> void:
	if transport != "steam":
		return
	if response != 1:
		status = "IMPOSSIBLE DE REJOINDRE LE SALON (%d)" % response
		return
	lobby_id = id
	var owner: int = steam.getLobbyOwner(id)
	if owner != steam.getSteamID():
		peer_steam_id = owner
		status = "SALON REJOINT : CONNEXION A %s..." % str(steam.getFriendPersonaName(owner))
		_send(["hello", VERSION], true)


func _on_lobby_chat_update(id: int, changed: int, _making: int, state: int) -> void:
	if id != lobby_id or changed == steam.getSteamID():
		return
	if state == 1:
		if is_host:
			status = "%s ARRIVE..." % str(steam.getFriendPersonaName(changed))
		return
	# quelqu'un a quitté le salon
	if is_host:
		_peer_gone(changed)
	elif changed == peer_steam_id:
		_lost("L'HOTE A QUITTE LE SALON")


func _on_p2p_session_request(remote: int) -> void:
	# l'hôte accepte les membres de son salon, l'invité n'accepte que l'hôte
	if is_host or remote == peer_steam_id:
		steam.acceptP2PSessionWithUser(remote)


# ================================================================ ENet (IP)

func enet_host() -> int:
	close()
	transport = "enet"
	is_host = true
	me = 0
	_enet = ENetMultiplayerPeer.new()
	var err := _enet.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		status = "IMPOSSIBLE D'OUVRIR LE PORT %d" % PORT
		transport = ""
		return err
	n_players = 1
	_peer_idx.clear()
	in_match = false
	_enet.peer_disconnected.connect(_on_peer_left)
	status = "EN ATTENTE DE JOUEURS (PORT %d)" % PORT
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", LAN_PORT)
	_beacon_t = 0.0
	return OK


static func machine_name() -> String:
	for v in ["COMPUTERNAME", "HOSTNAME", "USERNAME", "USER"]:
		var n := OS.get_environment(v)
		if n != "":
			return n.to_upper().substr(0, 20)
	return "PC"


## Tolère jusqu'à 60 s de silence côté ENet (VPN lents type Radmin).
func _slow_link(pid: int) -> void:
	if _enet == null:
		return
	var p := _enet.get_peer(pid)
	if p:
		p.set_timeout(64, 20000, 60000)


func _on_peer_left(pid: int) -> void:
	# appelé pendant _enet.poll() : rien n'est détruit ici même (la connexion
	# fermée en pleine lecture fait planter), tout se fait juste après
	call_deferred("_peer_gone", pid)


func _peer_gone(pid: int) -> void:
	if transport == "":
		return
	if not is_host:
		_lost("L'HOTE EST PARTI")
		return
	if not _peer_idx.has(pid):
		return # un invité refusé (mauvaise version, partie pleine) : rien à faire
	if in_match:
		_lost("UN JOUEUR EST PARTI")
		return
	# au hangar : on retire juste ce joueur, les autres sont renumérotés
	_peer_idx.erase(pid)
	_rtts.erase(pid)
	_rtts_rep.erase(pid)
	_update_rtt()
	var order := _peer_idx.keys()
	order.sort_custom(func(a, b): return int(_peer_idx[a]) < int(_peer_idx[b]))
	n_players = 1 + order.size()
	for i in order.size():
		_peer_idx[order[i]] = i + 1
		_send_raw(var_to_bytes(["welcome", VERSION, i + 1, n_players]), true, order[i])
	_send(["roster", n_players], true)
	status = "%d JOUEURS CONNECTES" % n_players if n_players > 1 else "EN ATTENTE DE JOUEURS (PORT %d)" % PORT
	emit_signal("message", ["roster", n_players])


func _lan_update(delta: float) -> void:
	# Hôte avec des places libres : annonce toutes les secondes
	if _beacon and transport == "enet" and is_host and n_players < MAX_PLAYERS and not in_match:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = 1.0
			_beacon.put_packet(var_to_bytes(["DEADFRAME", VERSION, "%s  %d/%d" % [machine_name(), n_players, MAX_PLAYERS]]))
	# Menu en ligne ouvert : écoute des annonces
	if scanning and _listen == null:
		_listen = PacketPeerUDP.new()
		if _listen.bind(LAN_PORT) != OK:
			_listen = null
	elif not scanning and _listen:
		_listen.close()
		_listen = null
		lan_games.clear()
	if _listen:
		while _listen.get_available_packet_count() > 0:
			var p := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var v = bytes_to_var(p)
			if typeof(v) == TYPE_ARRAY and v.size() >= 3 and str(v[0]) == "DEADFRAME" and int(v[1]) == VERSION:
				lan_games[ip] = {"name": str(v[2]), "t": Time.get_ticks_msec()}
		for ip in lan_games.keys():
			if Time.get_ticks_msec() - int(lan_games[ip].t) > 3500:
				lan_games.erase(ip)


func enet_join(ip: String) -> int:
	close()
	transport = "enet"
	is_host = false
	me = 1
	_enet = ENetMultiplayerPeer.new()
	var err := _enet.create_client(ip, PORT)
	if err != OK:
		status = "ADRESSE INVALIDE"
		transport = ""
		return err
	status = "CONNEXION A %s..." % ip
	_since_rx = 0.0
	return OK


## Adresses IP de cette machine (à donner à l'autre joueur en réseau local).
static func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			out.append(a)
	return out


# ================================================================ envoi / réception

func _send(msg: Array, reliable := false) -> void:
	var data := var_to_bytes(msg)
	if sim_mtu > 0 and not reliable and data.size() > sim_mtu:
		return
	if sim_lag_ms > 0 or sim_loss > 0.0:
		if not reliable and randf() < sim_loss:
			return
		_outbox.append([Time.get_ticks_msec() + sim_lag_ms, data, reliable])
		return
	_send_raw(data, reliable)


func _send_raw(data: PackedByteArray, reliable: bool, target := 0, except := 0) -> void:
	match transport:
		"enet":
			if _enet == null or _enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
				return
			_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
			_enet.transfer_channel = 0
			if except != 0:
				# relais de l'hôte : vers tous les invités sauf l'expéditeur
				for pid in _peer_idx.keys():
					if pid != except:
						_enet.set_target_peer(pid)
						_enet.put_packet(data)
				return
			_enet.set_target_peer(target if target != 0 else MultiplayerPeer.TARGET_PEER_BROADCAST)
			_enet.put_packet(data)
		"steam":
			if not steam_ok:
				return
			var st := 2 if reliable else 0
			if not is_host:
				if peer_steam_id != 0:
					steam.sendP2PPacket(peer_steam_id, data, st, 0)
			elif target != 0:
				steam.sendP2PPacket(target, data, st, 0)
			else:
				for sid in _peer_idx:
					if int(sid) != except:
						steam.sendP2PPacket(int(sid), data, st, 0)


func send(msg: Array) -> void:
	_send(msg, true)


func _process(delta: float) -> void:
	if steam_ok:
		steam.run_callbacks()
	_lan_update(delta)
	if transport == "":
		return
	while not _outbox.is_empty() and _outbox[0][0] <= Time.get_ticks_msec():
		var o: Array = _outbox.pop_front()
		_send_raw(o[1], o[2])
	match transport:
		"enet":
			_enet.poll()
			# poll() ou un message reçu peut fermer la connexion (joueur parti,
			# refus de l'hôte) : on s'arrête net si elle n'existe plus
			while _enet != null and transport == "enet" and _enet.get_available_packet_count() > 0:
				var pid := _enet.get_packet_peer()
				var p := _enet.get_packet()
				var kind := _receive(p, pid)
				if _enet == null or transport != "enet":
					return
				# l'hôte relaie les commandes et choix d'un invité vers les autres
				if is_host and kind in ["in", "hash", "pick"] and _peer_idx.size() > 1:
					_send_raw(p, kind != "in", 0, pid)
			if _enet == null or transport != "enet":
				return
			if _enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not link_ok:
				# client : la liaison ENet est montée, on se présente
				if not is_host and _ping_t <= 0.0:
					_slow_link(1)
					_send(["hello", VERSION], true)
					_ping_t = 0.5
		"steam":
			if steam_ok:
				for _i in 128:
					var size: int = steam.getAvailableP2PPacketSize(0)
					if size <= 0:
						break
					var pk: Dictionary = steam.readP2PPacket(size, 0)
					var sid := int(pk.get("remote_steam_id", pk.get("steam_id_remote", 0)))
					if not is_host and sid != peer_steam_id:
						continue
					var p: PackedByteArray = pk.get("data", PackedByteArray())
					var kind := _receive(p, sid)
					if transport != "steam":
						return
					if is_host and kind in ["in", "hash", "pick"] and _peer_idx.size() > 1:
						_send_raw(p, kind != "in", 0, sid)
				# invité : se présente à l'hôte tant que la liaison n'est pas montée
				if not is_host and not link_ok and peer_steam_id != 0 and _ping_t <= 0.0:
					_send(["hello", VERSION], true)
					_ping_t = 0.5
	_ping_t -= delta
	if link_ok:
		_since_rx += minf(delta, 0.1)
		if _ping_t <= 0.0:
			_ping_t = 0.5
			_send(["ping", Time.get_ticks_msec(), me, rtt])
		if _since_rx > TIMEOUT:
			_lost("CONNEXION PERDUE")
	elif not is_host and transport == "enet":
		_since_rx += minf(delta, 0.1)
		if _since_rx > 20.0:
			_lost("AUCUNE REPONSE DE L'HOTE")


func _receive(data: PackedByteArray, pid := 0) -> String:
	var v = bytes_to_var(data)
	if typeof(v) != TYPE_ARRAY or v.is_empty():
		return ""
	var msg: Array = v
	_since_rx = 0.0
	var kind := str(msg[0])
	match kind:
		"hello":
			if not is_host:
				return kind
			if int(msg[1]) != VERSION:
				_send_raw(var_to_bytes(["bye", "VERSIONS DIFFERENTES"]), true, pid)
				return kind
			if _peer_idx.has(pid):
				return kind
			if in_match or n_players >= MAX_PLAYERS:
				_send_raw(var_to_bytes(["bye", "PARTIE PLEINE OU EN COURS"]), true, pid)
				return kind
			_peer_idx[pid] = n_players
			_slow_link(pid)
			_welcome(n_players, pid)
		"welcome":
			if int(msg[1]) != VERSION:
				_lost("VERSIONS DU JEU DIFFERENTES : TELECHARGEZ LA DERNIERE")
				return kind
			me = int(msg[2])
			n_players = int(msg[3])
			if link_ok:
				emit_signal("message", ["reindex", me])
			if not link_ok:
				link_ok = true
				status = "CONNECTE"
				emit_signal("connected")
		"roster":
			n_players = int(msg[1])
			emit_signal("message", msg)
		"ping":
			if is_host and msg.size() > 3:
				# l'invité dit aussi son propre ping : on garde le pire des deux
				_rtts_rep[pid] = float(msg[3])
				_update_rtt()
			if is_host:
				_send(["pong", msg[1], msg[2]])
			else:
				_send(["pong", msg[1], 0])
		"pong":
			if int(msg[2]) != me:
				return kind
			var r := (Time.get_ticks_msec() - int(msg[1])) / 1000.0
			if not is_host:
				rtt = r if rtt <= 0.0 else lerpf(rtt, r, 0.3)
				return kind
			var prev: float = _rtts.get(pid, 0.0)
			_rtts[pid] = r if prev <= 0.0 else lerpf(prev, r, 0.3)
			_update_rtt()
		"bye":
			_lost(str(msg[1]) if msg.size() > 1 else "L'ADVERSAIRE EST PARTI")
		"in":
			_on_inputs(msg)
		"hash":
			if int(msg[1]) == match_id and int(msg[2]) < hashes.size():
				hashes[int(msg[2])][int(msg[3])] = int(msg[4])
				_check_hash(int(msg[3]))
		_:
			emit_signal("message", msg)
	return kind


## Hôte : accueille un invité (son numéro de joueur) et prévient tout le monde.
func _welcome(idx: int, pid: int) -> void:
	n_players = maxi(n_players, idx + 1)
	_send_raw(var_to_bytes(["welcome", VERSION, idx, n_players]), true, pid)
	_send(["roster", n_players], true)
	status = "%d JOUEURS CONNECTES" % n_players
	if not link_ok:
		link_ok = true
		emit_signal("connected")
	else:
		emit_signal("message", ["roster", n_players])


func _lost(reason: String) -> void:
	var was := transport != ""
	close()
	status = reason
	if was:
		emit_signal("disconnected", reason)


func close() -> void:
	if transport != "" and link_ok:
		_send(["bye", "L'ADVERSAIRE EST PARTI"], true)
	if _enet:
		_enet.close()
		_enet = null
	if _beacon:
		_beacon.close()
		_beacon = null
	if steam_ok and lobby_id != 0:
		steam.leaveLobby(lobby_id)
		if peer_steam_id != 0:
			steam.closeP2PSessionWithUser(peer_steam_id)
		for sid in _peer_idx:
			if typeof(sid) == TYPE_INT and int(sid) > 1000:
				steam.closeP2PSessionWithUser(int(sid))
	lobby_id = 0
	peer_steam_id = 0
	_peer_idx.clear()
	n_players = 1
	in_match = false
	transport = ""
	link_ok = false
	rtt = 0.0
	_rtts.clear()
	_rtts_rep.clear()
	_ping_t = 0.0
	_since_rx = 0.0


# ================================================================ lockstep

## Délai d'entrée conseillé d'après le ping (images à 60/s).
func suggested_delay() -> int:
	if rtt <= 0.0:
		return 6 # ping pas encore mesuré : délai prudent
	# à 3 ou 4, les commandes des invités passent par l'hôte : deux trajets
	var one_way := rtt * (1.0 if n_players > 2 else 0.5)
	return clampi(int(ceil(one_way * 60.0)) + 3, 3, 66)


func begin_match(id: int, d: int, local: PlayerInput) -> void:
	match_id = id
	delay = d
	local_input = local
	in_match = true
	frames = []
	hashes = []
	acks = []
	their_acks = []
	desync_tick = -1
	var empty := PlayerInput.new().to_frame()
	for i in n_players:
		var f := {}
		for t in delay:
			f[t] = empty
		frames.append(f)
		hashes.append({})
		acks.append(delay - 1)
		var ta := []
		ta.resize(n_players)
		ta.fill(-1)
		their_acks.append(ta)


## Appelé une fois par image de simulation. Produit nos commandes pour
## l'image t + délai et dit si l'image t peut être jouée (commandes de tous là).
func ready_for(t: int, dt: float) -> bool:
	var mine: Dictionary = frames[me]
	var lt := t + delay
	if not mine.has(lt):
		local_input.poll(dt)
		mine[lt] = _q(local_input.to_frame())
	acks[me] = lt
	_send_inputs(lt)
	for i in n_players:
		if not frames[i].has(t):
			return false
	return true


## Commandes compactes : 7 flottants 32 bits + 1 entier = 32 octets par image.
## Les valeurs sont arrondies en 32 bits AVANT d'être jouées, chez soi aussi :
## tous les PC simulent exactement les mêmes nombres.
const FRAME_BYTES := 32
const CHUNK := 30 # images par paquet : ~1 Ko, sous la taille d'un paquet VPN


static func _q(f: Array) -> Array:
	var pf := PackedFloat32Array([f[0], f[1], f[2], f[3], f[4], f[5], f[6]])
	return [pf[0], pf[1], pf[2], pf[3], pf[4], pf[5], pf[6], int(f[7])]


static func _pack(list: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(list.size() * FRAME_BYTES)
	for i in list.size():
		var f: Array = list[i]
		var o := i * FRAME_BYTES
		for c in 7:
			b.encode_float(o + c * 4, f[c])
		b.encode_u32(o + 28, int(f[7]))
	return b


static func _unpack(b: PackedByteArray) -> Array:
	var out := []
	for i in b.size() / FRAME_BYTES:
		var o := i * FRAME_BYTES
		var f := []
		for c in 7:
			f.append(b.decode_float(o + c * 4))
		f.append(b.decode_u32(o + 28))
		out.append(f)
	return out


func _send_inputs(latest: int) -> void:
	# on renvoie tout ce que le plus en retard des autres n'a pas encore reçu,
	# en petits paquets (un gros paquet découpé se perd en entier sur un VPN)
	var lowest := latest
	for j in n_players:
		if j != me:
			lowest = mini(lowest, int(their_acks[j][me]))
	var first := maxi(lowest + 1, latest - maxi(40, delay + 20))
	first = maxi(first, delay)
	if first > latest:
		first = latest
	var start := first
	while start <= latest:
		var stop := mini(latest, start + CHUNK - 1)
		var list := []
		for t in range(start, stop + 1):
			list.append(frames[me].get(t, frames[me].get(latest)))
		_send(["in", match_id, me, acks.duplicate(), start, _pack(list)])
		start = stop + 1


func _on_inputs(msg: Array) -> void:
	if int(msg[1]) != match_id or frames.is_empty():
		return
	var from := int(msg[2])
	if from < 0 or from >= n_players or from == me:
		return
	var their: Array = msg[3]
	for k in mini(their.size(), n_players):
		their_acks[from][k] = maxi(int(their_acks[from][k]), int(their[k]))
	var first: int = msg[4]
	if typeof(msg[5]) != TYPE_PACKED_BYTE_ARRAY:
		return
	var list: Array = _unpack(msg[5])
	var theirs: Dictionary = frames[from]
	for i in list.size():
		if not theirs.has(first + i):
			theirs[first + i] = list[i]
	while theirs.has(int(acks[from]) + 1):
		acks[from] = int(acks[from]) + 1


func frame(idx: int, t: int) -> Array:
	if idx >= frames.size():
		return []
	return frames[idx].get(t, [])


## Oubli des vieilles images (la mémoire ne grossit pas pendant le match).
func forget_before(t: int) -> void:
	for d in frames:
		for k in d.keys():
			if k < t - 120:
				d.erase(k)


## Empreinte de l'état, comparée entre les deux PC : détecte une désynchro.
func post_hash(t: int, h: int) -> void:
	hashes[me][t] = h
	_send(["hash", match_id, me, t, h], true)
	_check_hash(t)


func _check_hash(t: int) -> void:
	if not hashes[me].has(t) or desync_tick >= 0:
		return
	for i in n_players:
		if hashes[i].has(t) and hashes[i][t] != hashes[me][t]:
			desync_tick = t
			push_warning("Desynchronisation a l'image %d" % t)
			return
