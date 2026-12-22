class_name Net
extends Node
## Jeu en ligne à deux, par échange des commandes (« lockstep » avec délai).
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
const VERSION := 12 # protocole : les deux jeux doivent avoir le même
const STEAM_APP_ID := 480
const TIMEOUT := 6.0

var transport := "" # "", "enet", "steam"
var is_host := false
var me := 0 # 0 = hôte, 1 = invité (index du mecha)
var status := "" # texte affiché dans le menu
var link_ok := false # liaison établie (bonjour échangé)
var rtt := 0.0 # aller-retour en secondes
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
var frames := [{}, {}] # tick -> commandes, par joueur
var peer_ack := -1 # dernière image de nos commandes reçue par l'autre (contiguë)
var my_ack := -1 # dernière image contiguë des commandes de l'autre
var local_input: PlayerInput
var hashes := [{}, {}]
var desync_tick := -1
# Tests : mauvaise connexion simulée (retard en ms, perte de paquets non fiables)
var sim_lag_ms := 0
var sim_loss := 0.0
var _outbox := [] # [heure d'envoi, données, fiable]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_steam()


# ================================================================ Steam

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	steam = Engine.get_singleton("Steam")
	OS.set_environment("SteamAppId", str(STEAM_APP_ID))
	OS.set_environment("SteamGameId", str(STEAM_APP_ID))
	var ok := false
	var r = null
	if steam.has_method("steamInitEx"):
		r = steam.steamInitEx()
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
	steam.createLobby(1, 2) # 1 = amis seulement, 2 joueurs


func steam_invite() -> void:
	if steam_ok and lobby_id != 0:
		steam.activateGameOverlayInviteDialog(lobby_id)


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
	status = "SALON CREE : INVITEZ UN AMI"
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
	if state == 1 and is_host and peer_steam_id == 0:
		peer_steam_id = changed # un ami est entré dans le salon
		status = "%s ARRIVE..." % str(steam.getFriendPersonaName(changed))
	elif state != 1 and changed == peer_steam_id:
		_lost("L'ADVERSAIRE A QUITTE LE SALON")


func _on_p2p_session_request(remote: int) -> void:
	if remote == peer_steam_id or (is_host and peer_steam_id == 0):
		steam.acceptP2PSessionWithUser(remote)


# ================================================================ ENet (IP)

func enet_host() -> int:
	close()
	transport = "enet"
	is_host = true
	me = 0
	_enet = ENetMultiplayerPeer.new()
	var err := _enet.create_server(PORT, 1)
	if err != OK:
		status = "IMPOSSIBLE D'OUVRIR LE PORT %d" % PORT
		transport = ""
		return err
	status = "EN ATTENTE D'UN ADVERSAIRE (PORT %d)" % PORT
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


func _lan_update(delta: float) -> void:
	# Hôte en attente : annonce toutes les secondes
	if _beacon and transport == "enet" and is_host and not link_ok:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = 1.0
			_beacon.put_packet(var_to_bytes(["DEADFRAME", VERSION, machine_name()]))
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
	if sim_lag_ms > 0 or sim_loss > 0.0:
		if not reliable and randf() < sim_loss:
			return
		_outbox.append([Time.get_ticks_msec() + sim_lag_ms, data, reliable])
		return
	_send_raw(data, reliable)


func _send_raw(data: PackedByteArray, reliable: bool) -> void:
	match transport:
		"enet":
			if _enet == null or _enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
				return
			_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
			_enet.transfer_channel = 0
			_enet.set_target_peer(MultiplayerPeer.TARGET_PEER_BROADCAST)
			_enet.put_packet(data)
		"steam":
			if steam_ok and peer_steam_id != 0:
				steam.sendP2PPacket(peer_steam_id, data, 2 if reliable else 0, 0)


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
			while _enet.get_available_packet_count() > 0:
				var p := _enet.get_packet()
				_receive(p)
			if _enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not link_ok:
				# client : la liaison ENet est montée, on se présente
				if not is_host and _ping_t <= 0.0:
					_send(["hello", VERSION], true)
					_ping_t = 0.5
		"steam":
			if steam_ok:
				for _i in 64:
					var size: int = steam.getAvailableP2PPacketSize(0)
					if size <= 0:
						break
					var pk: Dictionary = steam.readP2PPacket(size, 0)
					if int(pk.get("remote_steam_id", pk.get("steam_id_remote", 0))) == peer_steam_id or peer_steam_id == 0:
						_receive(pk.get("data", PackedByteArray()))
	_ping_t -= delta
	if link_ok:
		_since_rx += delta
		if _ping_t <= 0.0:
			_ping_t = 0.5
			_send(["ping", Time.get_ticks_msec()])
		if _since_rx > TIMEOUT:
			_lost("CONNEXION PERDUE")
	elif not is_host and transport == "enet":
		_since_rx += delta
		if _since_rx > 10.0:
			_lost("AUCUNE REPONSE DE L'HOTE")


func _receive(data: PackedByteArray) -> void:
	var v = bytes_to_var(data)
	if typeof(v) != TYPE_ARRAY or v.is_empty():
		return
	var msg: Array = v
	_since_rx = 0.0
	match str(msg[0]):
		"hello":
			if int(msg[1]) != VERSION:
				_send(["bye", "VERSIONS DIFFERENTES"], true)
				_lost("VERSIONS DU JEU DIFFERENTES : TELECHARGEZ LA DERNIERE")
				return
			if is_host:
				_send(["hello", VERSION], true)
			if not link_ok:
				link_ok = true
				status = "CONNECTE"
				emit_signal("connected")
		"ping":
			_send(["pong", msg[1]])
		"pong":
			var r := (Time.get_ticks_msec() - int(msg[1])) / 1000.0
			rtt = r if rtt <= 0.0 else lerpf(rtt, r, 0.3)
		"bye":
			_lost(str(msg[1]) if msg.size() > 1 else "L'ADVERSAIRE EST PARTI")
		"in":
			_on_inputs(msg)
		"hash":
			if int(msg[1]) == match_id:
				hashes[1 - me][int(msg[2])] = int(msg[3])
				_check_hash(int(msg[2]))
		_:
			emit_signal("message", msg)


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
	lobby_id = 0
	peer_steam_id = 0
	transport = ""
	link_ok = false
	rtt = 0.0
	_ping_t = 0.0
	_since_rx = 0.0


# ================================================================ lockstep

## Délai d'entrée conseillé d'après le ping (images à 60/s).
func suggested_delay() -> int:
	if rtt <= 0.0:
		return 5 # ping pas encore mesuré : délai prudent
	return clampi(int(ceil(rtt * 0.5 * 60.0)) + 2, 3, 9)


func begin_match(id: int, d: int, local: PlayerInput) -> void:
	match_id = id
	delay = d
	local_input = local
	frames = [{}, {}]
	hashes = [{}, {}]
	peer_ack = -1
	my_ack = -1
	desync_tick = -1
	var empty := PlayerInput.new().to_frame()
	for t in delay:
		frames[0][t] = empty
		frames[1][t] = empty
	my_ack = delay - 1


## Appelé une fois par image de simulation. Produit nos commandes pour
## l'image t + délai et dit si l'image t peut être jouée.
func ready_for(t: int, dt: float) -> bool:
	var mine: Dictionary = frames[me]
	var lt := t + delay
	if not mine.has(lt):
		local_input.poll(dt)
		mine[lt] = local_input.to_frame()
	_send_inputs(lt)
	return frames[1 - me].has(t)


func _send_inputs(latest: int) -> void:
	var first := maxi(peer_ack + 1, latest - 40)
	first = maxi(first, delay)
	if first > latest:
		first = latest
	var list := []
	for t in range(first, latest + 1):
		list.append(frames[me].get(t, frames[me].get(latest)))
	_send(["in", match_id, my_ack, first, list])


func _on_inputs(msg: Array) -> void:
	if int(msg[1]) != match_id:
		return
	peer_ack = maxi(peer_ack, int(msg[2]))
	var first: int = msg[3]
	var list: Array = msg[4]
	var theirs: Dictionary = frames[1 - me]
	for i in list.size():
		if not theirs.has(first + i):
			theirs[first + i] = list[i]
	while theirs.has(my_ack + 1):
		my_ack += 1


func frame(idx: int, t: int) -> Array:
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
	_send(["hash", match_id, t, h], true)
	_check_hash(t)


func _check_hash(t: int) -> void:
	if hashes[0].has(t) and hashes[1].has(t) and hashes[0][t] != hashes[1][t] and desync_tick < 0:
		desync_tick = t
		push_warning("Desynchronisation a l'image %d" % t)
