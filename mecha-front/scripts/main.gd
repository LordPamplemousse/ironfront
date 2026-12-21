extends Node
## DEADFRAME : menus, écran partagé, caméras, manches et interface.

const ROUND_TIME := 99.0
const WINS_NEEDED := 2
const P_COLORS := [Color(1.0, 0.6, 0.15), Color(0.3, 0.8, 1.0)]
const DIFF_NAMES := ["FACILE", "NORMALE", "DIFFICILE"]
const DIFF_LEVEL := [0.15, 0.55, 0.95]
const GAME_VERSION := "0.6"
const MENU := ["solo", "versus", "online", "diff", "volume", "music", "sens", "full", "controls", "quit"]
const VIRTUAL_H := 270.0 # l'interface est pensée en 480x270 puis agrandie (texte net)
const SHRINK := 3 # la 3D est rendue en basse résolution (look PS1)

var world: Node3D
var arena: Arena
var fx: Fx
var sfx: Sfx
var view_root: Control
var ui: Control
var font: Font
var mechs: Array[Mech] = []
var views := []

var mode := "title" # title, controls, select, intro, fight, ko, result
var mode_t := 0.0
var versus := false
var difficulty := 1
var menu_i := 0
var sel := [[0, 0], [0, 1]] # [inutilisé (ancienne famille), classe] par joueur
var ready_p := [false, false]
var ai_pick := [0, 0]
var events := [["", 0.0], ["", 0.0]] # message de démembrement par joueur
var wins := [0, 0]
var round_n := 1
var timer := ROUND_TIME
var fighting := false
var message := ""
var sub_message := ""
var msg_t := 0.0
var paused := false
var hp_show := [1.0, 1.0]
var chain := [0, 0]
var chain_t := [0.0, 0.0]
var last_winner := -1
var ko_ticks := 0
var _axis_latch := {}
# Simulation à pas fixe
const TICK_RATE := 60
const INTRO_TICKS := 78
const KO_TICKS := 170
var rng := RandomNumberGenerator.new() # aléatoire de la simulation (graine par manche)
var match_seed := 0
var tick := 0 # images depuis le début de la manche
var freeze := 0
# Enregistrement / rejeu des commandes
var recording := false
var rec := {}
var replay := {}
# Réglages (sauvegardés)
var volume := 5
var sens := 5
var fullscreen := true
# Interface : échelle et zones cliquables
var k := 1.0
var hits := [] # [Rect2, String action]
var mouse_v := Vector2(-100, -100)


func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	arena = Arena.new()
	world.add_child(arena)
	fx = Fx.new()
	world.add_child(fx)
	sfx = Sfx.new()
	add_child(sfx)
	_start_music()
	net = Net.new()
	add_child(net)
	net.connected.connect(_on_net_connected)
	net.disconnected.connect(_on_net_lost)
	net.message.connect(_on_net_message)
	view_root = Control.new()
	view_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_root)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_draw_ui)
	get_viewport().size_changed.connect(_layout_views)
	_load_settings()
	_go_title()


func _load_settings() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		volume = int(c.get_value("audio", "volume", 5))
		music_vol = int(c.get_value("audio", "music", 6))
		sens = int(c.get_value("input", "sens", 5))
		fullscreen = bool(c.get_value("video", "fullscreen", true))
		ip_text = str(c.get_value("net", "ip", ""))
		if int(c.get_value("input", "binds_v", 0)) == 2: # v2 : boutons de souris inclus
			PlayerInput.binds_from_save(c.get_value("input", "binds", null))
	_apply_settings()


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "volume", volume)
	c.set_value("audio", "music", music_vol)
	c.set_value("input", "sens", sens)
	c.set_value("video", "fullscreen", fullscreen)
	c.set_value("net", "ip", ip_text)
	c.set_value("input", "binds", PlayerInput.binds_to_save())
	c.set_value("input", "binds_v", 2)
	c.save("user://settings.cfg")


var music_vol := 6
var music: AudioStreamPlayer


## Musique du jeu, en boucle (lue directement depuis le fichier MP3).
func _start_music() -> void:
	var path := "res://audio/music.mp3"
	var st: AudioStreamMP3 = null
	if ResourceLoader.exists(path):
		# version exportée : le MP3 est une ressource importée
		st = load(path) as AudioStreamMP3
	if st == null and FileAccess.file_exists(path):
		st = AudioStreamMP3.new()
		st.data = FileAccess.get_file_as_bytes(path)
	if st == null:
		return
	st.loop = true
	music = AudioStreamPlayer.new()
	music.stream = st
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	_apply_settings()
	music.play()


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume / 10.0, 0.0001)) if volume > 0 else -80.0)
	if music:
		music.volume_db = linear_to_db(music_vol / 10.0) - 8.0 if music_vol > 0 else -80.0
	PlayerInput.mouse_sens = 0.0026 * sens / 5.0
	PlayerInput.stick_sens = 3.2 * (0.5 + sens / 10.0)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and not DisplayServer.get_name() == "headless":
		DisplayServer.window_set_mode(want)


# ================================================================ vues

func _set_views(n: int) -> void:
	for v in views:
		v.cont.queue_free()
	views.clear()
	for i in n:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.stretch_shrink = SHRINK
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view_root.add_child(c)
		var vp := SubViewport.new()
		vp.world_3d = get_viewport().find_world_3d()
		vp.audio_listener_enable_3d = false
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		c.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 72.0
		cam.near = 0.1
		cam.far = 160.0
		vp.add_child(cam)
		cam.current = true
		views.append({"cont": c, "vp": vp, "cam": cam, "follow": i, "yaw": 0.0, "pos": Vector3.ZERO, "shake": 0.0, "kick": 0.0, "snap": true, "hurt": 0.0, "speed": 0.0})
	_layout_views()


func _layout_views() -> void:
	var size := ui.get_viewport_rect().size if ui else Vector2(480, 270)
	var n := views.size()
	for i in n:
		var c: SubViewportContainer = views[i].cont
		var w := size.x / n
		c.position = Vector2(i * w, 0)
		c.size = Vector2(w - (1.0 if n > 1 and i == 0 else 0.0), size.y)


func _update_cams(delta: float) -> void:
	for v in views:
		var cam: Camera3D = v.cam
		v.shake = maxf(0.0, v.shake - delta * 2.5)
		v.kick = maxf(0.0, v.kick - delta * 5.0)
		var shake: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * v.shake * 0.5
		if mode in ["title", "controls", "online"]:
			var a := mode_t * 0.12
			cam.global_position = Vector3(cos(a) * 32.0, 13.0 + sin(a * 0.7) * 3.0, sin(a) * 32.0)
			cam.look_at(Vector3(0, 2, 0))
			cam.fov = 70.0
			continue
		if mode == "select":
			cam.global_position = Vector3(0, 4.2, 7.4)
			cam.look_at(Vector3(0, 3.7, 0))
			cam.fov = 60.0
			continue
		if mechs.size() < 2:
			continue
		var m: Mech = mechs[v.follow]
		v.hurt = maxf(0.0, v.hurt - delta * 3.0)
		# Visée libre : la caméra suit l'orientation de visée du mecha
		var fwd := m.aim_flat()
		var adir := m.aim_dir()
		var anchor := m.global_position + Vector3.UP * (1.3 if m.legless() else 2.4)
		var desired := m.cam_origin()
		var q := PhysicsRayQueryParameters3D.create(anchor, desired, 1)
		var hit := m.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			desired = hit.position + (anchor - hit.position).normalized() * 0.5
		if v.snap:
			v.pos = desired
			v.snap = false
		# position un peu amortie (inertie), orientation directe (réactivité de la visée)
		v.pos = v.pos.lerp(desired, clampf(18.0 * delta, 0.0, 1.0))
		# Recul du tir : la caméra est projetée en arrière et le viseur saute.
		var kick: float = v.kick * v.kick
		cam.global_position = v.pos + shake - fwd * kick * 1.2 + Vector3.UP * kick * 0.3
		cam.look_at(cam.global_position + adir * 20.0 + shake * 0.6 + Vector3.UP * kick * 2.5, Vector3.UP)
		# Champ de vision qui s'ouvre avec la vitesse réelle : on sent l'accélération
		var hv := Vector3(m.velocity.x, 0, m.velocity.z).length()
		var want_fov := 70.0 + clampf((hv - 8.0) * 0.55, 0.0, 16.0)
		if m.state in ["dash", "dashstrike", "ram"]:
			want_fov += 6.0
		v.speed = hv
		cam.fov = lerpf(cam.fov, want_fov, clampf(10.0 * delta, 0.0, 1.0)) + kick * 1.5


# ================================================================ services pour les mechas

func spawn_projectile(owner: Mech, kind: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	var p := Projectile.new()
	world.add_child(p)
	p.setup(self, owner, kind, pos, v, dmg)


## Une pièce vient d'être arrachée : message pour la victime et l'attaquant.
func part_event(m: Mech, part: String) -> void:
	var i := mechs.find(m)
	if i < 0 or mode in ["title", "controls", "select", "online"]:
		return
	var mine := ""
	var theirs := ""
	match part:
		"legless":
			mine = "PLUS DE JAMBES !\nMODE TOURELLE : DEGATS +30%"
			theirs = "ENNEMI IMMOBILISE\n...MAIS TOUJOURS DANGEREUX"
		"overheat":
			mine = "SURCHAUFFE !"
		"guard_break":
			events[i] = ["GARDE BRISEE !", 1.4]
			events[1 - i] = ["GARDE ENNEMIE BRISEE !", 1.4]
			return
		_:
			var info: Array = MechData.PARTS[part]
			mine = "%s DETRUIT\n%s" % [info[1], info[2]]
			theirs = "%s ENNEMI ARRACHE !" % info[1]
	events[i] = [mine, 2.5]
	# Arrachage : gros gel d'image et explosion sonore
	hitstop(0.22)
	sfx.play("boom", m.global_position, -2.0)
	for v in views:
		v.shake = maxf(v.shake, 1.0 if v.follow == i else 0.6)
	if theirs != "":
		events[1 - i] = [theirs, 2.0]


func parry_event(defender: Mech, attacker: Mech) -> void:
	var i := mechs.find(defender)
	if i < 0 or mode in ["title", "controls", "select", "online"]:
		return
	events[i] = ["PARADE PARFAITE !\nRIPOSTE : DEGATS +60%", 1.6]
	if attacker and attacker.state in ["melee", "slam"]:
		events[1 - i] = ["CONTRE !\nSYSTEMES SONNES", 1.4]
	for v in views:
		v.shake = maxf(v.shake, 0.5)


func kick(m: Mech, amount: float) -> void:
	var i := mechs.find(m)
	for v in views:
		if v.follow == i:
			v.kick = maxf(v.kick, clampf(amount, 0.0, 1.0) * 1.0 + 0.3)
			v.shake = maxf(v.shake, amount * 0.5)


func shake_at(pos: Vector3, amount: float) -> void:
	for v in views:
		var k := 1.0
		if mechs.size() == 2 and mode not in ["title", "controls"]:
			k = clampf(1.0 - mechs[v.follow].global_position.distance_to(pos) / 30.0, 0.2, 1.0)
		v.shake = maxf(v.shake, amount * k)


## Gel d'image : compté en images de simulation (déterministe).
func hitstop(t: float) -> void:
	freeze = maxi(freeze, int(round(t * TICK_RATE)))


func frozen() -> bool:
	return freeze > 0 or net_stall


var hit_log := {}


func on_hit(m: Mech, dmg: float) -> void:
	if OS.is_debug_build() and m.target:
		var key: String = m.target.id + ":" + m.target.state
		hit_log[key] = hit_log.get(key, 0.0) + dmg
	var i := mechs.find(m)
	if i < 0:
		return
	# La victime sent le coup : tremblement et voile rouge
	for v in views:
		if v.follow == i:
			v.shake = maxf(v.shake, clampf(dmg / 60.0, 0.15, 0.9))
			v.hurt = maxf(v.hurt, clampf(dmg / 80.0, 0.25, 0.8))
	chain[i] = chain[i] + 1 if chain_t[i] > 0.0 else 1
	chain_t[i] = 1.1


func on_mech_died(m: Mech) -> void:
	sfx.play("ko")
	var loser := mechs.find(m)
	var w := 1 - loser
	if mode in ["title", "controls", "online"]:
		get_tree().create_timer(2.5).timeout.connect(_demo_reset)
		return
	if mode != "fight":
		return
	_end_round(w, "K.O. !")


func _demo_reset() -> void:
	if mode in ["title", "controls", "online"]:
		_reset_positions()


func _end_round(w: int, msg: String) -> void:
	fighting = false
	last_winner = w
	if w >= 0:
		wins[w] += 1
	_set_mode("ko")
	ko_ticks = 0
	message = msg
	sub_message = ("%s REMPORTE LA MANCHE" % _pname(w)) if w >= 0 else "EGALITE"
	msg_t = 99.0
	hitstop(0.35)


func _pname(i: int) -> String:
	if i < 0 or i >= mechs.size():
		return ""
	var who := "J%d" % (i + 1)
	if net_on:
		who = "VOUS :" if i == net_me else "ADVERSAIRE :"
	elif not versus and i == 1:
		who = "IA"
	return "%s %s" % [who, mechs[i].data.name]


# ================================================================ modes

func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0


func _clear_world() -> void:
	for m in mechs:
		m.queue_free()
	mechs.clear()
	for p in get_tree().get_nodes_in_group("projectile"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("debris"):
		p.queue_free()
	fx.clear()
	freeze = 0


func _make_mechs(ids: Array, inputs: Array) -> void:
	_clear_world()
	for i in 2:
		var m := Mech.new()
		world.add_child(m)
		m.setup(self, ids[i][0], ids[i][1], i)
		m.input = inputs[i]
		mechs.append(m)
	mechs[0].target = mechs[1]
	mechs[1].target = mechs[0]
	for i in 2:
		if inputs[i] is AIInput:
			inputs[i].me = mechs[i]
	_reset_positions()


func _reset_positions() -> void:
	for p in get_tree().get_nodes_in_group("projectile"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("debris"):
		p.queue_free()
	for i in mechs.size():
		var sp: Vector3 = arena.spawns[i]
		mechs[i].reset_round(sp, -sp.normalized())
	for v in views:
		v.snap = true
	hp_show = [1.0, 1.0]
	chain = [0, 0]


func _go_title() -> void:
	get_tree().paused = false
	paused = false
	if net_on:
		net_on = false
		net.close()
	_set_mode("title")
	_demo_world()


## Combat IA contre IA en fond des menus.
func _demo_world() -> void:
	sfx.db_offset = -14.0
	_set_views(1)
	var cl: Array = MechData.CLASSES.duplicate()
	cl.shuffle()
	var a := AIInput.new()
	var b := AIInput.new()
	a.level = 0.7
	b.level = 0.7
	_make_mechs([[MechData.frame_of(cl[0]), cl[0]], [MechData.frame_of(cl[1]), cl[1]]], [a, b])
	fighting = true
	message = ""


func _go_select() -> void:
	_set_mode("select")
	sfx.db_offset = 0.0
	if net_on:
		ready_p[net_me] = false # l'adversaire a peut-être déjà choisi
		_send_pick()
	else:
		ready_p = [false, false]
	ai_pick = [randi() % MechData.FAMILIES.size(), randi() % MechData.CLASSES.size()]
	_set_views(1)
	_make_preview()


func _make_preview() -> void:
	_make_mechs(_picked_ids(), [PlayerInput.new(), PlayerInput.new()])
	fighting = false
	mechs[0].global_position = Vector3(-1.7, 2.6, 0)
	mechs[1].global_position = Vector3(1.7, 2.6, 0)
	for m in mechs:
		m.look_dir = Vector3(0, 0, 1)
		m.yaw = 0.0


func _picked_ids() -> Array:
	var out := []
	for p in 2:
		var s: Array = sel[p] if (p == 0 or versus) else ai_pick
		var c: String = MechData.CLASSES[s[1]]
		out.append([MechData.frame_of(c), c])
	return out


func _start_match(seed := -1) -> void:
	match_seed = seed if seed >= 0 else randi()
	rec = {}
	sfx.db_offset = 0.0
	events = [["", 0.0], ["", 0.0]]
	var ids := _picked_ids()
	var pads := Input.get_connected_joypads()
	var in1 := PlayerInput.new()
	in1.scheme = 0
	in1.mouse = true
	var in2: PlayerInput
	if versus:
		in2 = PlayerInput.new()
		in2.scheme = 1
		if pads.size() >= 2:
			in1.pad = pads[0]
			in2.pad = pads[1]
		elif pads.size() == 1:
			in2.pad = pads[0]
	else:
		if pads.size() >= 1:
			in1.pad = pads[0]
		in2 = AIInput.new()
		(in2 as AIInput).level = DIFF_LEVEL[difficulty]
	if net_on:
		# En ligne : les deux mechas lisent les commandes synchronisées
		var n0 := NetInput.new()
		var n1 := NetInput.new()
		n0.game = self
		n1.game = self
		n0.index = 0
		n1.index = 1
		in1.pad = pads[0] if pads.size() > 0 else -1
		net.begin_match(match_seed, net_delay, in1)
		net_tick = 0
		net_cur = 0
		ready_p = [false, false]
		_set_views(1)
		_make_mechs(ids, [n0, n1])
		views[0].follow = net_me
		wins = [0, 0]
		round_n = 1
		_start_round()
		return
	_set_views(2 if versus else 1)
	_make_mechs(ids, [in1, in2])
	wins = [0, 0]
	round_n = 1
	_start_round()


func _start_round() -> void:
	rng.seed = hash([match_seed, round_n])
	tick = 0
	freeze = 0
	_reset_positions()
	fx.clear()
	timer = ROUND_TIME
	fighting = false
	_set_mode("intro")
	message = "MANCHE %d" % round_n
	sub_message = ""
	msg_t = 99.0
	sfx.play("ok")


## La simulation avance ici, à 60 images/s fixes : début de manche, chrono,
## fin de manche. Main passe avant les mechas dans l'arbre.
func _physics_process(_delta: float) -> void:
	if paused:
		return
	if net_on and mode in ["intro", "fight", "ko"]:
		# En ligne : on ne joue l'image que si les commandes des deux joueurs sont là
		net_stall = not net.ready_for(net_tick, 1.0 / TICK_RATE)
		if net_stall:
			stall_t += 1.0 / TICK_RATE
			return
		stall_t = 0.0
		net_cur = net_tick
		net_tick += 1
		if net_cur % 120 == 0:
			net.forget_before(net_cur)
			if mode == "fight":
				net.post_hash(net_cur, state_dump().hash())
	else:
		net_stall = false
	tick += 1
	if freeze > 0:
		freeze -= 1
		return
	match mode:
		"intro":
			if tick >= INTRO_TICKS:
				message = "COMBAT !"
				msg_t = 0.8
				fighting = true
				sfx.play("fight")
				_set_mode("fight")
		"fight":
			# Pas de limite de temps : la manche se joue jusqu'à la destruction.
			if false:
				timer = 0.0
				var r0 := mechs[0].hp / mechs[0].max_hp
				var r1 := mechs[1].hp / mechs[1].max_hp
				_end_round(-1 if is_equal_approx(r0, r1) else (0 if r0 > r1 else 1), "TEMPS ECOULE")
		"ko":
			ko_ticks += 1
			if ko_ticks >= KO_TICKS:
				if last_winner >= 0 and wins[last_winner] >= WINS_NEEDED:
					_set_mode("result")
					message = "%s GAGNE !" % _pname(last_winner)
					sub_message = "ENTREE : REVANCHE    ECHAP : MENU"
					msg_t = 999.0
					sfx.play("fight")
				else:
					round_n += 1
					_start_round()


func record_input(idx: int, inp: PlayerInput) -> void:
	rec["%d:%d:%d" % [round_n, tick, idx]] = inp.to_frame()


func replay_frame(idx: int):
	return replay.get("%d:%d:%d" % [round_n, tick, idx])


## Empreinte de l'état de la simulation (test de déterminisme).
func state_dump() -> String:
	var a := [tick, round_n, timer, freeze, rng.state, wins]
	for m in mechs:
		a.append([m.global_position, m.velocity, m.hp, m.en, m.state, m.state_t, m.aim_yaw, m.aim_pitch, m.yaw, m.part_hp.values(), m.lost.keys(), m.ammo, m.stun_t, m.locked, m.lock_t, m.lock_cd])
	for p in get_tree().get_nodes_in_group("projectile"):
		a.append([p.kind, p.global_position])
	return var_to_str(a)


func _process(delta: float) -> void:
	var rd := delta
	if paused:
		rd = 0.0
	quit_ask = maxf(0.0, quit_ask - delta)
	if net:
		net.scanning = mode == "online" and net.transport == ""
	mode_t += rd
	msg_t -= rd
	for i in 2:
		events[i][1] -= rd
		chain_t[i] -= delta
		if i < mechs.size():
			var r: float = mechs[i].hp / mechs[i].max_hp
			hp_show[i] = r if r > hp_show[i] else move_toward(hp_show[i], r, rd * 0.5)
	# Souris capturée pendant le combat, libre dans les menus et la pause
	var want_cap := mode in ["intro", "fight", "ko"] and not paused and quit_ask <= 0.0 and DisplayServer.window_is_focused()
	var mm := Input.MOUSE_MODE_CAPTURED if want_cap else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mm and DisplayServer.get_name() != "headless":
		Input.mouse_mode = mm
	_update_cams(rd if paused else delta)
	ui.queue_redraw()


# ================================================================ entrées des menus

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and bind_wait.size() == 2:
		# Écran COMMANDES : la touche pressée devient celle de l'action choisie
		if e.physical_keycode == KEY_ESCAPE:
			pass
		elif e.physical_keycode in [KEY_BACKSPACE, KEY_DELETE]:
			PlayerInput.set_bind(bind_wait[0], bind_wait[1], 0)
		else:
			PlayerInput.set_bind(bind_wait[0], bind_wait[1], e.physical_keycode)
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed and bind_wait.size() == 2 and bind_wait[0] == 0 \
			and e.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		# bouton de souris choisi pour l'action (joueur 1 : clavier + souris)
		PlayerInput.set_bind(0, bind_wait[1], PlayerInput.MOUSE + e.button_index)
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and _ip_key(e):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		# Volume par le caractère tapé (- et +), quelle que soit la disposition du clavier
		var ch: String = char(e.unicode) if e.unicode > 0 else ""
		var numpad: bool = e.physical_keycode in [KEY_KP_ADD, KEY_KP_SUBTRACT]
		if ch in ["-", "+", "="] and not (numpad and mode in ["intro", "fight", "ko"]):
			_change_setting("volume", -1 if ch == "-" else 1)
			return
		_key(e.physical_keycode)
	elif e is InputEventJoypadButton and e.pressed:
		_pad_button(e.device, e.button_index)
	elif e is InputEventJoypadMotion:
		_pad_axis(e.device, e.axis, e.axis_value)
	elif e is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if net_on and net.local_input:
				# en ligne : la souris pilote nos commandes locales (envoyées au réseau)
				net.local_input.add_mouse(e.relative)
			else:
				for m in mechs:
					if m.input:
						m.input.add_mouse(e.relative)
		else:
			mouse_v = e.position / k
			_mouse_hover()
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		mouse_v = e.position / k
		if e.button_index == MOUSE_BUTTON_LEFT:
			_mouse_click()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_action("back_pad", 0)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
			var a := _hit_at()
			var mi := -1
			for pre in ["menu:", "menuL:", "menuR:"]:
				if a.begins_with(pre):
					mi = int(a.substr(pre.length()))
			if mi >= 0 and MENU[mi] in ["diff", "volume", "music", "sens"]:
				# molette sur un réglage : monter / baisser
				_change_setting(MENU[mi], 1 if up else -1)
			elif mode == "select":
				_action("up" if up else "down", 0)


## Zones cliquables enregistrées pendant le dessin (coordonnées virtuelles).
func _hit(r: Rect2, action: String) -> bool:
	hits.append([r, action])
	return r.has_point(mouse_v)


func _hit_at() -> String:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(mouse_v):
			return hits[i][1]
	return ""


func _mouse_hover() -> void:
	var a := _hit_at()
	if mode == "title" and a.begins_with("menu:"):
		var i := int(a.substr(5))
		if i != menu_i:
			menu_i = i
			sfx.play("menu")


func _mouse_click() -> void:
	var a := _hit_at()
	if a == "":
		if mode == "controls":
			_action("back", 0)
		return
	if a.begins_with("lan:"):
		lan_pick = a.substr(4)
		_online_action("join_lan")
		return
	if a.begins_with("bind:"):
		var parts := a.substr(5).split(":")
		bind_wait = [int(parts[0]), int(parts[1])]
		sfx.play("menu")
		return
	if a == "binds_reset":
		PlayerInput.reset_binds()
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		return
	if a.begins_with("menu:"):
		menu_i = int(a.substr(5))
		_action("right" if MENU[menu_i] in ["diff", "volume", "music", "sens"] else "ok", 0)
	elif a.begins_with("menuL:") or a.begins_with("menuR:"):
		# boutons - et + des réglages (menu principal et pause)
		var mi := int(a.substr(6))
		if mode == "title":
			menu_i = mi
		_change_setting(MENU[mi], -1 if a.begins_with("menuL:") else 1)
	elif a.begins_with("act:"):
		_action(a.substr(4), 0)
	elif a == "resume":
		paused = false
		get_tree().paused = false
	elif a == "to_title":
		_go_title()


func _key(kc: int) -> void:
	var p := -1
	var a := ""
	match kc:
		KEY_W: a = "up"; p = 0
		KEY_S: a = "down"; p = 0
		KEY_A: a = "left"; p = 0
		KEY_D: a = "right"; p = 0
		KEY_SPACE, KEY_F, KEY_G: a = "ok"; p = 0
		KEY_UP, KEY_I, KEY_KP_8: a = "up"; p = 1
		KEY_DOWN, KEY_K, KEY_KP_5: a = "down"; p = 1
		KEY_LEFT, KEY_J, KEY_KP_4: a = "left"; p = 1
		KEY_RIGHT, KEY_L, KEY_KP_6: a = "right"; p = 1
		KEY_ENTER, KEY_KP_ENTER, KEY_KP_0, KEY_N: a = "ok"; p = 1
		KEY_ESCAPE: a = "back"
		KEY_BACKSPACE: a = "quit"
		KEY_F11:
			fullscreen = not fullscreen
			_apply_settings()
			_save_settings()
		KEY_PAGEDOWN:
			_change_setting("volume", -1)
		KEY_PAGEUP:
			_change_setting("volume", 1)
	if a != "":
		_action(a, p)


func _change_setting(id: String, d: int) -> void:
	match id:
		"diff": difficulty = (difficulty + 3 + d) % 3
		"volume": volume = clampi(volume + d, 0, 10)
		"music": music_vol = clampi(music_vol + d, 0, 10)
		"sens": sens = clampi(sens + d, 1, 10)
		"full": fullscreen = not fullscreen
	_apply_settings()
	_save_settings()
	sfx.play("menu")


func _pad_player(device: int) -> int:
	var pads := Input.get_connected_joypads()
	var idx := pads.find(device)
	if versus and pads.size() == 1:
		return 1
	return clampi(idx, 0, 1)


func _pad_button(device: int, b: int) -> void:
	var p := _pad_player(device)
	match b:
		JOY_BUTTON_DPAD_UP: _action("up", p)
		JOY_BUTTON_DPAD_DOWN: _action("down", p)
		JOY_BUTTON_DPAD_LEFT: _action("left", p)
		JOY_BUTTON_DPAD_RIGHT: _action("right", p)
		JOY_BUTTON_A: _action("ok", p)
		JOY_BUTTON_B: _action("back_pad", p)
		JOY_BUTTON_START: _action("back" if mode in ["fight", "intro"] else "ok", p)
		JOY_BUTTON_BACK: _action("quit", p)


func _pad_axis(device: int, axis: int, v: float) -> void:
	if axis != JOY_AXIS_LEFT_X and axis != JOY_AXIS_LEFT_Y:
		return
	var key := "%d_%d" % [device, axis]
	var dir := 0 if absf(v) < 0.6 else int(signf(v))
	if _axis_latch.get(key, 0) == dir:
		return
	_axis_latch[key] = dir
	if dir == 0:
		return
	var p := _pad_player(device)
	if axis == JOY_AXIS_LEFT_X:
		_action("right" if dir > 0 else "left", p)
	else:
		_action("down" if dir > 0 else "up", p)


func _action(a: String, p: int) -> void:
	if mode in ["fight", "intro", "ko"] and net_on:
		# En ligne, pas de pause : ECHAP deux fois pour abandonner
		if a in ["back", "quit"]:
			if quit_ask > 0.0:
				_go_online()
				net_msg = "PARTIE ABANDONNEE"
			else:
				quit_ask = 2.0
		return
	if mode in ["fight", "intro", "ko"]:
		if a == "back" and mode != "ko":
			paused = not paused
			get_tree().paused = paused
			sfx.play("menu")
		elif paused and (a == "quit" or a == "back_pad"):
			if a == "quit":
				_go_title()
			else:
				paused = false
				get_tree().paused = false
		return
	match mode:
		"title":
			var id: String = MENU[menu_i]
			if a == "up":
				menu_i = (menu_i + MENU.size() - 1) % MENU.size()
				sfx.play("menu")
			elif a == "down":
				menu_i = (menu_i + 1) % MENU.size()
				sfx.play("menu")
			elif id in ["diff", "volume", "music", "sens", "full"] and a in ["left", "right", "ok"]:
				_change_setting(id, -1 if a == "left" else 1)
			elif a == "ok":
				sfx.play("ok")
				match id:
					"solo":
						versus = false
						_go_select()
					"versus":
						versus = true
						_go_select()
					"online":
						_go_online()
					"controls":
						_set_mode("controls")
					"quit":
						get_tree().quit()
		"controls":
			if a in ["ok", "back", "back_pad", "quit"]:
				bind_wait = []
				_set_mode("title")
				sfx.play("menu")
		"online":
			_online_action(a)
		"select":
			var who := p
			if not versus or who < 0:
				who = 0 if not versus else maxi(p, 0)
			if net_on:
				who = net_me
			if a in ["left", "right", "up", "down"]:
				if not ready_p[who]:
					# une seule liste : chaque classe est un mecha
					var back := a in ["left", "up"]
					sel[who][1] = (sel[who][1] + (MechData.CLASSES.size() - 1 if back else 1)) % MechData.CLASSES.size()
					sfx.play("menu")
					_make_preview()
					if net_on:
						_send_pick()
			elif a == "ok" and net_on:
				ready_p[who] = true
				sfx.play("ok")
				_send_pick()
				_net_try_start()
			elif a == "ok":
				ready_p[who] = true
				sfx.play("ok")
				if ready_p[0] and (ready_p[1] or not versus):
					_start_match()
			elif a == "ok_all":
				ready_p = [true, true]
				sfx.play("ok")
				_start_match()
			elif a in ["back", "back_pad", "quit"]:
				if ready_p[who]:
					ready_p[who] = false
					if net_on:
						_send_pick()
				elif net_on:
					_go_online()
				else:
					_go_title()
				sfx.play("menu")
		"result":
			if a == "ok" and net_on:
				_go_select() # revanche : on choisit à nouveau, puis l'hôte relance
			elif a == "ok":
				_start_match()
			elif a in ["back", "back_pad", "quit"] and net_on:
				_go_online()
			elif a in ["back", "back_pad", "quit"]:
				_go_title()


# ================================================================ dessin de l'interface
# Tout est dessiné dans un repère virtuel de 270 px de haut, agrandi d'un
# facteur k. Le texte, lui, est rendu à sa vraie taille : il reste net.

func _txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var fs := maxi(6, int(round(size * k)))
	var w := width * k if width > 0.0 else -1.0
	var p := pos * k
	ui.draw_string_outline(font, p, s, align, w, fs, maxi(2, int(k * 1.6)), Color(0, 0, 0, 0.9))
	ui.draw_string(font, p, s, align, w, fs, col)
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))


func _bar(r: Rect2, v: float, ghost: float, col: Color) -> void:
	ui.draw_rect(r.grow(1), Color(0, 0, 0, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ghost, 0, 1), r.size.y)), Color(1, 1, 1, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), col)
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), 1)), col.lightened(0.4))


## Bouton cliquable.
func _button(r: Rect2, label: String, action: String, col := Color(1, 0.85, 0.3)) -> void:
	var over := _hit(r, action)
	ui.draw_rect(r, Color(0.25, 0.15, 0.08, 0.85) if over else Color(0, 0, 0, 0.6))
	ui.draw_rect(r, col if over else col.darkened(0.4), false, 1.0)
	_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4), label, 10, col if over else Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_ui() -> void:
	var real := ui.get_viewport_rect().size
	k = real.y / VIRTUAL_H
	var size := real / k
	hits.clear()
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	match mode:
		"title": _draw_title(size)
		"controls": _draw_controls(size)
		"select": _draw_select(size)
		"online": _draw_online(size)
		_: _draw_hud(size)
	if msg_t > 0.0 and message != "" and mode not in ["title", "controls", "select", "online"]:
		var pulse := 1.0 + 0.06 * sin(mode_t * 12.0)
		_txt(Vector2(0, size.y * 0.42), message, int(34 * pulse), Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if sub_message != "":
			_txt(Vector2(0, size.y * 0.42 + 22), sub_message, 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if mode == "result":
		_button(Rect2(size.x / 2 - 110, size.y * 0.42 + 40, 100, 20), "REVANCHE", "act:ok")
		_button(Rect2(size.x / 2 + 10, size.y * 0.42 + 40, 100, 20), "MENU", "act:back")
	if paused:
		ui.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		_txt(Vector2(0, size.y * 0.42), "PAUSE", 32, Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(0, size.y * 0.42 + 22), "ECHAP / START : REPRENDRE      RETOUR ARRIERE / SELECT : MENU", 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_button(Rect2(size.x / 2 - 110, size.y * 0.42 + 36, 100, 20), "REPRENDRE", "resume")
		_button(Rect2(size.x / 2 + 10, size.y * 0.42 + 36, 100, 20), "MENU", "to_title")
		_draw_settings_line(size, size.y * 0.42 + 74)
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _menu_label(id: String) -> String:
	match id:
		"solo": return "1 JOUEUR  -  CONTRE L'IA"
		"versus": return "2 JOUEURS  -  ECRAN PARTAGE"
		"online": return "EN LIGNE  -  STEAM / LAN / IP"
		"diff": return "IA : < %s >" % DIFF_NAMES[difficulty]
		"volume": return "VOLUME : < %d / 10 >" % volume
		"music": return "MUSIQUE : < %d / 10 >" % music_vol
		"sens": return "SENSIBILITE VISEE : < %d / 10 >" % sens
		"full": return "PLEIN ECRAN : %s" % ("OUI" if fullscreen else "NON")
		"controls": return "COMMANDES"
		"quit": return "QUITTER"
	return id


func _draw_settings_line(size: Vector2, y: float) -> void:
	var ids := ["volume", "music", "sens", "full"]
	for j in 4:
		var i: int = MENU.find(ids[j])
		var r := Rect2(size.x / 2 - 226 + j * 114, y, 110, 18)
		var over := _hit(r, "menu:%d" % i)
		ui.draw_rect(r, Color(0, 0, 0, 0.6))
		if over:
			ui.draw_rect(r, Color(1, 0.85, 0.3), false, 1.0)
		var label := _menu_label(ids[j]).replace("< ", "").replace(" >", "").replace("SENSIBILITE VISEE", "VISEE").replace(" / 10", "")
		_txt(Vector2(r.position.x, y + 13), label, 9, Color(1, 0.85, 0.3) if over else Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if ids[j] != "full":
			_pm_buttons(r, i)


## Boutons - et + bien visibles, de chaque côté d'un réglage.
func _pm_buttons(r: Rect2, i: int) -> void:
	var s := r.size.y - 4.0
	for side in [0, 1]:
		var b := Rect2(r.position.x + 2 if side == 0 else r.end.x - 2 - s, r.position.y + 2, s, s)
		var over := _hit(b, ("menuL:%d" if side == 0 else "menuR:%d") % i)
		ui.draw_rect(b, Color(1, 0.85, 0.3, 0.9) if over else Color(0.25, 0.2, 0.3, 0.9))
		_txt(Vector2(b.position.x, b.position.y + s - 3), "-" if side == 0 else "+", 11, Color(0, 0, 0) if over else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s)


func _draw_title(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.05, 0.02, 0.06, 0.35))
	var y := 62.0
	_txt(Vector2(3, y + 3), "DEADFRAME", 46, Color(0.5, 0.1, 0.05), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, y), "DEADFRAME", 46, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, y + 18), "7 MECHAS  //  COMBAT D'ARENE  //  DEMEMBREMENT", 10, Color(0.85, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for i in MENU.size():
		var id: String = MENU[i]
		var yy := 104.0 + i * 15.0
		var r := Rect2(size.x / 2 - 120, yy - 11.5, 240, 15)
		_hit(r, "menu:%d" % i)
		var sel_i := i == menu_i
		if id in ["diff", "volume", "music", "sens"]:
			_pm_buttons(r, i)
		var col := Color(1, 0.85, 0.3) if sel_i else Color(0.8, 0.78, 0.85)
		if sel_i:
			ui.draw_rect(r, Color(0.3, 0.15, 0.05, 0.55))
		_txt(Vector2(0, yy), _menu_label(id), 12 if sel_i else 11, col, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(size.x - 60, 10), "VERSION " + GAME_VERSION, 8, Color(0.7, 0.65, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 54)
	_txt(Vector2(0, size.y - 8), "SOURIS, CLAVIER OU MANETTE   -   F11 : PLEIN ECRAN   -   VOLUME : - / + OU MOLETTE", 9, Color(0.7, 0.65, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_controls(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.02, 0.05, 0.85))
	_txt(Vector2(0, 26), "COMMANDES", 24, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, 40), "Cliquez sur une action puis appuyez sur une touche ou un bouton de souris (J1). ECHAP : annuler, RETOUR ARRIERE : effacer", 7, Color(0.75, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(10, 12, 100, 16), "PAR DEFAUT", "binds_reset")
	var cw := (size.x - 20.0) / 3.0
	for s in 2:
		var x := 10.0 + s * cw
		_txt(Vector2(x, 52), ["JOUEUR 1 (clavier + souris)", "JOUEUR 2 (clavier droit)"][s], 10, P_COLORS[s])
		for i in PlayerInput.NAMES.size():
			var r := Rect2(x, 55.0 + i * 8.2, cw - 8.0, 7.9)
			var id := "bind:%d:%d" % [s, i]
			var over := _hit(r, id)
			var waiting: bool = bind_wait.size() == 2 and bind_wait[0] == s and bind_wait[1] == i
			if waiting or over:
				ui.draw_rect(r, Color(1, 0.85, 0.3, 0.25) if waiting else Color(1, 1, 1, 0.08))
			var keys := []
			for k in PlayerInput.SCHEMES[s][i]:
				keys.append(PlayerInput.key_label(k))
			var kt := " / ".join(keys)
			if kt == "":
				kt = "SOURIS" if (s == 0 and i >= 10 and i <= 13) else "-"
			if waiting:
				kt = "TOUCHE ?" if int(mode_t * 3) % 2 == 0 else ""
			_txt(Vector2(r.position.x + 2, r.position.y + 6.5), PlayerInput.NAMES[i], 6, Color(0.8, 0.8, 0.85))
			_txt(Vector2(r.position.x + 62, r.position.y + 6.5), kt, 6, Color(1, 0.85, 0.3) if (waiting or over) else Color.WHITE)
	_txt(Vector2(10, 213), "Une action peut avoir une touche ET un bouton de souris : la nouvelle touche remplace l'ancienne touche.", 6, Color(0.75, 0.8, 0.9))
	var cols := [["", ""], ["", ""],
		["MANETTE", "STICK G   deplacement\nSTICK D   visee\nA         saut (maintenir : boost)\nLB        dash\nB         parade (maintenir : garde)\nL3        glissade\nX         coup leger\nY         coup lourd (maintenir : charge)\nX + Y     projection\nR3        verrouiller\nRT        tir\nCROIX H   recharger\nLT        arme 2\nRB        special\nSTART     pause"]]
	for i in range(2, 3):
		var x := 10.0 + i * (size.x - 20.0) / 3.0
		_txt(Vector2(x, 52), cols[i][0], 10, P_COLORS[i % 2] if i < 2 else Color(0.7, 1, 0.5))
		var ly := 62.0
		for line in str(cols[i][1]).split("\n"):
			_txt(Vector2(x, ly), line, 6, Color(0.9, 0.9, 0.95))
			ly += 7.4
	var tips := ["LEGER x3 = combo. LOURD : brise la garde (maintenir = charge). LEGER + LOURD = projection, passe la garde.",
		"PARADE PARFAITE juste avant l'impact : l'attaquant est sonne, les tirs renvoyes. Maintenir PARADE = GARDE (coute de l'EN).",
		"Sonne ? DASH ou PARADE pour vous degager. Au 3e coup recu a la suite, vous encaissez sans etre sonne.",
		"Une seule jauge EN : dash, propulseurs, parade, charge, special. La vider bloque toute esquive un moment.",
		"VERROUILLAGE (3 s, recharge 10 s) : la camera suit l'ennemi. Sinon visee libre. Lourd en l'air = ecrasement. Glissade : sous les tirs."]
	for i in tips.size():
		_txt(Vector2(0, 222 + i * 8.5), tips[i], 6, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(size.x - 110, 12, 100, 16), "RETOUR", "act:back")


func _draw_select(size: Vector2) -> void:
	_txt(Vector2(0, 20), "CHOIX DU MECHA", 20, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for p in 2:
		var x := 8.0 if p == 0 else size.x - 160.0
		var s: Array = sel[p] if (p == 0 or versus) else ai_pick
		var cn: String = MechData.CLASSES[s[1]]
		var d: Dictionary = MechData.make(MechData.frame_of(cn), cn)
		var col: Color = P_COLORS[p]
		var human := p == 0 or versus
		var label := "J%d" % (p + 1) if human else "IA (%s)" % DIFF_NAMES[difficulty]
		if net_on:
			label = ("VOUS" if p == net_me else "ADVERSAIRE") + (" (HOTE)" if p == 0 else "")
			human = p == net_me
		ui.draw_rect(Rect2(x - 4, 28, 160, 214), Color(0, 0, 0, 0.62))
		ui.draw_rect(Rect2(x - 4, 28, 160, 2), col)
		_txt(Vector2(x, 40), label, 9, col)
		if p == (net_me if net_on else 0):
			# flèches cliquables pour le joueur 1 (en ligne : pour soi)
			_hit(Rect2(x - 4, 44, 76, 22), "act:left")
			_hit(Rect2(x + 76, 44, 80, 22), "act:right")
			var r := Rect2(x - 4, 44, 160, 22)
			if r.has_point(mouse_v):
				ui.draw_rect(r, Color(1, 1, 1, 0.08))
		_txt(Vector2(x, 62), ("< %s >" if human else "%s") % d.class_title, 18, d.glow)
		_txt(Vector2(x, 74), str(d.style), 8, Color(0.85, 0.85, 0.9))
		_txt(Vector2(x, 86), d.arms, 8, Color(1, 0.8, 0.5))
		var by := 98.0
		for kk in d.bars:
			_txt(Vector2(x, by + 6), kk, 8, Color(0.8, 0.8, 0.85))
			for b in 5:
				ui.draw_rect(Rect2(x + 54 + b * 18, by, 15, 6), col if b < d.bars[kk] else Color(0.25, 0.22, 0.28))
			by += 10.0
		var dy := by + 8.0
		for line in str(d.desc).split("\n"):
			_txt(Vector2(x, dy), line, 8, Color(0.85, 0.85, 0.9))
			dy += 9.0
		if str(d.get("secondary_name", "")) != "":
			_txt(Vector2(x, dy + 3), "ARME 2 : " + str(d.secondary_name), 9, Color(1, 0.8, 0.5))
			dy += 10.0
		_txt(Vector2(x, dy + 5), "SPECIAL : " + d.special_name, 9, d.glow)
		dy += 14.0
		for line in str(d.special_desc).split("\n"):
			_txt(Vector2(x, dy + 4), line, 8, Color(0.75, 0.9, 0.75))
			dy += 9.0
		if ready_p[p]:
			_txt(Vector2(x, 238), "PRET !", 12, Color(0.5, 1, 0.4))
	_button(Rect2(size.x / 2 - 55, size.y - 44, 110, 18), "PRET !" if net_on else "COMBATTRE", "act:ok_all" if versus and not net_on else "act:ok", Color(0.6, 1, 0.4))
	if net_on:
		var wait := "EN ATTENTE DE L'ADVERSAIRE..." if ready_p[net_me] and not ready_p[1 - net_me] else ("L'ADVERSAIRE EST PRET" if ready_p[1 - net_me] else "")
		_txt(Vector2(0, size.y - 50), wait, 9, Color(0.6, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(0, 30), "PING %d ms" % int(net.rtt * 1000.0), 8, Color(0.7, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(size.x / 2 - 40, size.y - 23, 80, 13), "RETOUR", "act:back")
	var hint := "J1 : Q/D ou Z/S pour changer, ESPACE    J2 : FLECHES + ENTREE" if versus else "CLIC SUR < > OU FLECHES / MOLETTE : CHANGER DE MECHA"
	_txt(Vector2(0, size.y - 2), hint, 7, Color(0.8, 0.75, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x)


const PART_COLOR_OK := Color(0.35, 0.9, 0.35)


## Schéma du mecha : chaque pièce change de couleur selon son état.
func _draw_parts(m: Mech, o: Vector2, s: float, title: String, col: Color) -> void:
	_txt(o + Vector2(0, -3), title, 8, col)
	var rects := {
		"head": Rect2(4, 0, 4, 3), "arm_l": Rect2(0, 4, 2.5, 6), "arm_r": Rect2(9.5, 4, 2.5, 6),
		"torso": Rect2(3, 4, 6, 6), "reactor": Rect2(13, 5, 3, 4),
		"leg_l": Rect2(3, 11, 2.5, 6), "leg_r": Rect2(6.5, 11, 2.5, 6),
	}
	for p in rects:
		var r: Rect2 = rects[p]
		var rr := Rect2(o + r.position * s + Vector2(0, 2), r.size * s)
		var c := Color(0.12, 0.1, 0.12)
		if m.lost.has(p):
			ui.draw_rect(rr, Color(0.1, 0.05, 0.05, 0.8))
			ui.draw_line(rr.position, rr.end, Color(0.9, 0.15, 0.1), 1.0)
			ui.draw_line(Vector2(rr.position.x, rr.end.y), Vector2(rr.end.x, rr.position.y), Color(0.9, 0.15, 0.1), 1.0)
			continue
		var full: float = m.max_hp * MechData.PARTS[p][0]
		var kk := clampf(m.part_hp[p] / full, 0.0, 1.0)
		c = Color(0.95, 0.2, 0.1).lerp(Color(1, 0.85, 0.2), clampf(kk * 2.0, 0, 1)).lerp(PART_COLOR_OK, clampf(kk * 2.0 - 1.0, 0, 1))
		ui.draw_rect(rr.grow(1), Color(0, 0, 0, 0.8))
		ui.draw_rect(rr, c)


func _draw_hud(size: Vector2) -> void:
	if mechs.size() < 2:
		return
	var n := views.size()
	var w := size.x / n
	for vi in n:
		var v = views[vi]
		var i: int = v.follow
		var m := mechs[i]
		var e := m.target
		var x0 := vi * w
		var col: Color = P_COLORS[i]
		var cam: Camera3D = v.cam
		# Lignes de vitesse sur les bords de l'écran
		var vsp: float = v.get("speed", 0.0)
		var fast_k := clampf((vsp - 14.0) / 22.0, 0.0, 1.0)
		if m.state in ["dash", "dashstrike", "ram"]:
			fast_k = maxf(fast_k, 0.8)
		if fast_k > 0.0 and not m.dead:
			var c := Vector2(x0 + w * 0.5, size.y * 0.5)
			var lc := Color(1, 1, 1, 0.22 * fast_k)
			for li in int(10 + 22 * fast_k):
				var ang := randf() * TAU
				var dirv := Vector2(cos(ang), sin(ang))
				var r0 := randf_range(0.42, 0.55) * maxf(w, size.y)
				var r1 := r0 + randf_range(20.0, 60.0) * fast_k
				ui.draw_line(c + dirv * r0, c + dirv * r1, lc, randf_range(1.0, 2.0))
		# Nom des capacités utilisées, au-dessus de chaque mecha
		for om in mechs:
			if om.callout_t > 0.0 and not cam.is_position_behind(om.global_position + Vector3.UP * 4.5):
				var sp2 := cam.unproject_position(om.global_position + Vector3.UP * 4.5) * SHRINK / k + Vector2(x0, 0)
				if sp2.x > x0 and sp2.x < x0 + w:
					var ca := clampf(om.callout_t * 3.0, 0.0, 1.0)
					var cc: Color = om.data.glow
					cc.a = ca
					var rise := (1.3 - om.callout_t) * 6.0
					ui.draw_rect(Rect2(sp2.x - 50, sp2.y - 9 - rise, 100, 12), Color(0, 0, 0, 0.55 * ca))
					_txt(Vector2(sp2.x - 50, sp2.y - rise), om.callout, 8, cc, HORIZONTAL_ALIGNMENT_CENTER, 100)
		# Voile rouge quand on encaisse
		if v.hurt > 0.0:
			ui.draw_rect(Rect2(x0, 0, w, size.y), Color(0.8, 0.05, 0.0, v.hurt * 0.3))
			var bw: float = 10.0 * v.hurt
			ui.draw_rect(Rect2(x0, 0, bw, size.y), Color(1, 0.1, 0, v.hurt * 0.5))
			ui.draw_rect(Rect2(x0 + w - bw, 0, bw, size.y), Color(1, 0.1, 0, v.hurt * 0.5))
		# Radar perturbé (tête arrachée ou brouillage) : neige et lignes parasites
		if m.radar_down() and not m.dead:
			var strength := 1.0 if m.jam_t > 0.0 else 0.45
			for kk in int(40 * strength):
				var yy := randf() * size.y
				ui.draw_rect(Rect2(x0 + randf() * w, yy, randf_range(4, 40), 1), Color(1, 1, 1, randf_range(0.05, 0.3) * strength))
			if randf() < 0.15 * strength:
				ui.draw_rect(Rect2(x0, randf() * size.y, w, randf_range(2, 10)), Color(0.6, 0.9, 1, 0.15))
		# Marqueur discret de l'ennemi (pas de verrouillage : il faut viser soi-même)
		if is_instance_valid(e) and not e.dead and not m.radar_down() and not cam.is_position_behind(e.hurt_center()):
			var sp := cam.unproject_position(e.hurt_center() + Vector3.UP * 2.2) * SHRINK / k + Vector2(x0, 0)
			if sp.x > x0 and sp.x < x0 + w:
				ui.draw_colored_polygon(PackedVector2Array([sp + Vector2(-3, -4), sp + Vector2(3, -4), sp + Vector2(0, 0)]), Color(1, 0.3, 0.2, 0.8))
		# Viseur au centre
		var c := Vector2(x0 + w * 0.5, size.y * 0.5)
		var on := m.aim_on_target()
		var rc := Color(1, 0.2, 0.15) if on else Color(1, 1, 1, 0.85)
		var gap: float = 3.0 + v.kick * 6.0 + (2.0 if m.radar_down() else 0.0)
		if m.radar_down():
			c += Vector2(randf_range(-2, 2), randf_range(-2, 2))
		for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			ui.draw_line(c + dv * gap, c + dv * (gap + 5.0), Color(0, 0, 0, 0.7), 2.0)
			ui.draw_line(c + dv * gap, c + dv * (gap + 5.0), rc, 1.0)
		ui.draw_rect(Rect2(c - Vector2(0.5, 0.5), Vector2(1, 1)), rc)
		if on:
			ui.draw_arc(c, gap + 7.0, 0, TAU, 16, rc, 1.0)
		# Nom, manches gagnées, schémas des pièces (le sien et celui de l'ennemi)
		var who := "J%d" % (i + 1) if (versus or i == 0) else "IA"
		if net_on:
			who = "VOUS" if i == net_me else "ADVERSAIRE"
		var nx := x0 + (20.0 if n > 1 and vi == 1 else 6.0)
		_txt(Vector2(nx, 13), "%s %s" % [who, m.data.name], 10, col)
		for kk in WINS_NEEDED:
			ui.draw_rect(Rect2(nx + 1 + kk * 9, 17, 7, 7), Color(1, 0.85, 0.3) if wins[i] > kk else Color(0.15, 0.12, 0.18))
		_draw_parts(m, Vector2(x0 + 8, 36), 2.0, "VOUS", col)
		# Pas d'état de l'ennemi à l'écran : on juge ses dégâts à l'œil (pièces arrachées, fuites)
		# Bas : dash, parade, boost, munitions, énergie, spéciale
		var by := size.y - 24.0
		# Jauge d'énergie unique : dash, propulseurs, parade, spéciale
		var emax: float = MechData.ENERGY.max
		var ec: Color = m.data.glow
		var elabel := "EN"
		if m.en_lock > 0.0:
			ec = Color(1, 0.2, 0.15) if int(mode_t * 8) % 2 == 0 else Color(0.5, 0.1, 0.1)
			elabel = "EN VIDE"
		elif m.dash_lock > 0.0:
			ec = Color(0.5, 0.1, 0.1)
		elif m.en < m.dash_cost():
			ec = Color(1, 0.6, 0.2)
		_txt(Vector2(x0 + 6, by - 2), elabel, 8, ec)
		_bar(Rect2(x0 + 52, by - 8, w * 0.32, 5), m.en / emax, m.en / emax, ec)
		# repère : coût d'un dash
		var dx := x0 + 52 + w * 0.32 * m.dash_cost() / emax
		ui.draw_rect(Rect2(dx, by - 9, 1, 7), Color(1, 1, 1, 0.6))
		var pc := Color(0.9, 0.95, 1) if m.parry_cd <= 0.0 else Color(0.35, 0.35, 0.4)
		if m.state == "parry":
			pc = Color(1, 1, 0.4)
		_txt(Vector2(x0 + 6, by - 14), "GARDE" if m.guarding else "PARADE", 8, pc)
		if m.state == "heavy" and m.heavy_charging:
			var cc: Color = Color(1, 1, 1) if m.heavy_charge >= 1.0 and int(mode_t * 10) % 2 == 0 else m.data.glow
			_txt(Vector2(x0 + w * 0.5 - 40, size.y * 0.5 + 34), "CHARGE", 7, cc, HORIZONTAL_ALIGNMENT_CENTER, 80)
			_bar(Rect2(x0 + w * 0.5 - 20, size.y * 0.5 + 37, 40, 3), m.heavy_charge, m.heavy_charge, cc)
		if m.riposte_t > 0.0:
			_txt(Vector2(x0 + 42, by - 14), "RIPOSTE !", 8, Color(1, 0.85, 0.3))
		if m.locked:
			_txt(Vector2(x0 + w * 0.5 - 40, size.y * 0.5 + 24), "VERROUILLE %.1f" % maxf(m.lock_t, 0.0), 7, Color(1, 0.35, 0.25), HORIZONTAL_ALIGNMENT_CENTER, 80)
		elif m.lock_cd > 0.0:
			_txt(Vector2(x0 + w * 0.5 - 40, size.y * 0.5 + 24), "VERROU : %d s" % ceili(m.lock_cd), 7, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if m.lost.has("arm_r"):
			_txt(Vector2(x0 + 6, by + 10), "LAME SECONDAIRE (TIR)", 8, Color(1, 0.7, 0.4))
		elif m.cls == "vanguard":
			_txt(Vector2(x0 + 6, by + 10), "BOUCLIER (TIR) : PARER", 8, Color(0.85, 0.85, 0.9) if not m.blocking else m.data.glow)
		elif m.reload_t > 0.0:
			var rr: float = 1.0 - m.reload_t / m.data.reload
			var rcol := Color(1, 0.4, 0.3) if int(mode_t * 5) % 2 == 0 else Color(1, 0.85, 0.4)
			_txt(Vector2(x0 + 6, by + 10), "BROUILLE" if m.jam_t > 0.0 else "RECHARGE", 8, rcol)
			_bar(Rect2(x0 + 52, by + 4, w * 0.25, 4), rr, rr, Color(1, 0.6, 0.2))
		else:
			_txt(Vector2(x0 + 6, by + 10), "CHARGEUR", 8, Color(0.85, 0.85, 0.9))
			var mag: int = m.data.mag
			var pw := clampf(w * 0.3 / mag, 2.0, 9.0)
			for kk in mag:
				ui.draw_rect(Rect2(x0 + 52 + kk * (pw + 1.0), by + 3, pw, 7), m.data.glow if kk < m.ammo else Color(0.2, 0.2, 0.25))
		var gy := by - 26.0
		if m.id == "therm":
			var hc := Color(1, 0.3, 0.05) if m.heat >= 60.0 else Color(1, 0.7, 0.2)
			_txt(Vector2(x0 + 6, gy), "CHALEUR", 8, Color(0.85, 0.85, 0.9))
			_bar(Rect2(x0 + 52, gy - 5, w * 0.25, 4), m.heat / 100.0, m.heat / 100.0, hc)
			gy -= 11.0
		var sp_ready := m.special_cd <= 0.0 and m.jam_t <= 0.0
		var sx := x0 + w - 6 - 76
		if str(m.data.get("secondary_name", "")) != "":
			# Arme secondaire de classe, au-dessus de la spéciale
			var s2_ready := m.sec_cd <= 0.0 and m.jam_t <= 0.0
			var s2c := Color(1, 0.8, 0.5) if s2_ready else Color(0.5, 0.5, 0.55)
			ui.draw_rect(Rect2(sx, by - 24, 76, 12), Color(0, 0, 0, 0.6))
			ui.draw_rect(Rect2(sx, by - 14, 76 * (1.0 - m.sec_cd / m.data.secondary_cd), 2), Color(1, 0.7, 0.3))
			_txt(Vector2(sx + 3, by - 16), str(m.data.secondary_name), 7, s2c)
		ui.draw_rect(Rect2(sx, by - 10, 76, 22), Color(0, 0, 0, 0.6))
		ui.draw_rect(Rect2(sx, by + 9, 76 * (1.0 - m.special_cd / m.data.special_cd), 3), m.data.glow)
		_txt(Vector2(sx + 3, by), str(m.data.special_name), 8, m.data.glow if sp_ready else Color(0.5, 0.5, 0.55))
		var sp_txt := "PRET !" if sp_ready else ("BROUILLE" if m.jam_t > 0.0 else "%.1f" % m.special_cd)
		_txt(Vector2(sx + 3, by + 8), sp_txt, 8, Color.WHITE if sp_ready else Color(0.6, 0.6, 0.6))
		# Statut ou dernier démembrement
		var st := ""
		var ev: Array = events[i]
		if ev[1] > 0.0:
			st = ev[0]
		elif m.overheat > 0.0:
			st = "SURCHAUFFE !"
		elif m.held_by:
			st = "PROJETE !"
		elif m.stun_t > 0.0 and m.hard_stun:
			st = "SONNE ! (OUVERT)"
		elif m.stun_t > 0.0:
			st = "SONNE : DASH OU PARADE !"
		elif m.frenzy_t > 0.0:
			st = "FRENESIE !"
		elif m.jam_t > 0.5:
			st = "SYSTEMES BROUILLES"
		elif m.id == "therm" and m.heat >= 60.0:
			st = "CHALEUR : DEGATS +30%"
		elif m.poison > 0.0:
			st = "EMPOISONNE"
		elif m.burn > 0.0:
			st = "EN FEU"
		if st != "":
			var blink := Color(1, 0.5, 0.2) if int(mode_t * 6) % 2 == 0 else Color(1, 1, 0.5)
			var lines := st.split("\n")
			for li in lines.size():
				_txt(Vector2(x0, size.y - 66 + li * 11), lines[li], 10, blink, HORIZONTAL_ALIGNMENT_CENTER, w)
	if n > 1:
		ui.draw_rect(Rect2(size.x / 2 - 1, 0, 2, size.y), Color(0, 0, 0))
	# Chrono
	# (plus de chrono : pas de limite de temps)
	if net_on:
		_txt(Vector2(size.x / 2 - 40, 26), "PING %d ms  DELAI %d" % [int(net.rtt * 1000.0), net_delay], 7, Color(0.7, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if stall_t > 0.25:
			_txt(Vector2(0, size.y * 0.3), "ATTENTE DE L'ADVERSAIRE...", 12, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if quit_ask > 0.0:
			_txt(Vector2(0, size.y * 0.3 + 14), "ECHAP ENCORE POUR ABANDONNER", 10, Color(1, 0.5, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.desync_tick >= 0:
			_txt(Vector2(0, 40), "DESYNCHRONISATION DETECTEE (image %d)" % net.desync_tick, 8, Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)


# ================================================================ en ligne

var net: Net
var net_on := false # un match ou un choix en ligne est en cours
var net_me := 0
var net_tick := 0 # image de simulation synchronisée
var net_cur := 0
var net_stall := false
var net_delay := 4
var stall_t := 0.0
var quit_ask := 0.0
var net_msg := ""
var ip_text := ""
var ip_focus := false
var lan_pick := ""
var bind_wait := [] # [joueur, action] en attente d'une touche


func _go_online() -> void:
	if net_on:
		net_on = false
	net.close()
	get_tree().paused = false
	paused = false
	_set_mode("online")
	_demo_world()
	ip_focus = false


func _on_net_connected() -> void:
	# Liaison établie : on passe au choix des mechas, à deux
	net_on = true
	net_me = net.me
	versus = true
	net_msg = ""
	ready_p = [false, false]
	sfx.play("ok")
	_go_select()


func _on_net_lost(reason: String) -> void:
	var was_on := net_on
	net_on = false
	net_msg = reason
	if was_on or mode in ["select", "intro", "fight", "ko", "result"]:
		_go_online()
	net_msg = reason
	sfx.play("ko")


func _send_pick() -> void:
	net.send(["pick", sel[net_me][1], ready_p[net_me]])


func _on_net_message(msg: Array) -> void:
	match str(msg[0]):
		"pick":
			var o := 1 - net_me
			sel[o][1] = clampi(int(msg[1]), 0, MechData.CLASSES.size() - 1)
			ready_p[o] = bool(msg[2])
			if mode == "select":
				_make_preview()
				_net_try_start()
		"start":
			if net.is_host:
				return
			# l'hôte lance le match : même graine, mêmes mechas, même délai
			sel[0][1] = int(msg[2])
			sel[1][1] = int(msg[3])
			net_delay = int(msg[4])
			_start_match(int(msg[1]))
		"steam_joining":
			if mode != "online":
				_go_online()


## L'hôte lance le match quand les deux joueurs sont prêts.
func _net_try_start() -> void:
	if not net.is_host or mode != "select" or not (ready_p[0] and ready_p[1]):
		return
	var seed := randi() % 1000000000
	net_delay = net.suggested_delay()
	net.send(["start", seed, sel[0][1], sel[1][1], net_delay])
	_start_match(seed)


func _online_action(a: String) -> void:
	if a in ["back", "back_pad", "quit"]:
		if net.transport != "":
			net.close()
			net.status = ""
		else:
			_go_title()
		sfx.play("menu")
	match a:
		"host_ip":
			net_msg = ""
			net.enet_host()
			sfx.play("ok")
		"join_ip", "join_lan":
			net_msg = ""
			var ip := ip_text.strip_edges()
			if a == "join_lan":
				ip = lan_pick
			if ip == "":
				ip_focus = true
				net_msg = "TAPEZ L'ADRESSE IP DE L'HOTE"
				return
			_save_settings()
			net.enet_join(ip)
			sfx.play("ok")
		"ip_field":
			ip_focus = true
		"steam_host":
			if net.steam_ok:
				net_msg = ""
				net.steam_host()
				sfx.play("ok")
		"steam_invite":
			net.steam_invite()
		"cancel":
			net.close()
			net.status = ""
			sfx.play("menu")


## Saisie de l'adresse IP (chiffres, points, deux-points, lettres d'un nom).
func _ip_key(e: InputEventKey) -> bool:
	if mode != "online" or net.transport != "":
		return false
	if e.keycode == KEY_V and e.ctrl_pressed:
		ip_text = DisplayServer.clipboard_get().strip_edges().substr(0, 60)
		ip_focus = true
		return true
	if not ip_focus:
		return false
	if e.physical_keycode == KEY_BACKSPACE:
		ip_text = ip_text.substr(0, maxi(0, ip_text.length() - 1))
		return true
	if e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_online_action("join_ip")
		return true
	if e.physical_keycode == KEY_ESCAPE:
		ip_focus = false
		return true
	var ch := char(e.unicode) if e.unicode > 0 else ""
	if ch != "" and ch.length() == 1 and (ch.is_valid_int() or ch in [".", ":", "-"] or (ch.to_lower() >= "a" and ch.to_lower() <= "z")):
		if ip_text.length() < 60:
			ip_text += ch
		return true
	return false


func _draw_online(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.02, 0.05, 0.8))
	_txt(Vector2(0, 34), "EN LIGNE", 24, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var cx := size.x / 2
	if net.transport != "":
		# Attente : hébergement, connexion, salon Steam
		var dots := ".".repeat(int(mode_t * 2) % 4)
		_txt(Vector2(0, 90), net.status + dots, 12, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.transport == "enet" and net.is_host:
			var ips := Net.local_ips()
			_txt(Vector2(0, 112), "Donnez a l'autre joueur votre adresse IP :", 9, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 128), "  /  ".join(ips) if not ips.is_empty() else "(aucune adresse locale)", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 146), "Meme reseau : cette adresse suffit. Par Internet : votre IP publique, et le port %d" % Net.PORT, 8, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 157), "(UDP) ouvert sur votre box. Plus simple par Internet : le salon Steam.", 8, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.transport == "steam" and net.is_host and net.lobby_id != 0:
			_button(Rect2(cx - 70, 120, 140, 18), "INVITER UN AMI STEAM", "act:steam_invite", Color(0.5, 0.8, 1))
		_button(Rect2(cx - 50, size.y - 40, 100, 18), "ANNULER", "act:cancel")
		return
	var y := 56.0
	# Steam
	_txt(Vector2(0, y), "STEAM (SPACEWAR)", 11, Color(0.5, 0.8, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if net.steam_ok:
		_button(Rect2(cx - 90, y + 6, 180, 16), "CREER UN SALON ET INVITER UN AMI", "act:steam_host", Color(0.5, 0.8, 1))
		_txt(Vector2(0, y + 31), "Connecte : %s. Pour rejoindre : acceptez l'invitation d'un ami dans Steam." % net.steam_name, 7, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	else:
		_txt(Vector2(0, y + 12), "Indisponible : Steam doit etre ouvert, et cette version du jeu", 8, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(0, y + 22), "doit contenir l'extension Steam (voir le README).", 8, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# LAN : parties annoncées sur le réseau local
	y = 102.0
	_txt(Vector2(0, y), "RESEAU LOCAL (LAN)", 11, Color(0.6, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var games: Array = net.lan_games.keys()
	if games.is_empty():
		_txt(Vector2(0, y + 13), "Recherche de parties" + ".".repeat(int(mode_t * 2) % 4) + "  (l'autre joueur clique HEBERGER ci-dessous)", 8, Color(0.6, 0.65, 0.6), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for gi in mini(games.size(), 2):
		var gip: String = games[gi]
		_button(Rect2(cx - 110, y + 5 + gi * 19, 220, 16), "REJOINDRE  %s  (%s)" % [net.lan_games[gip].name, gip], "lan:" + gip, Color(0.6, 1, 0.5))
	# IP
	y = 152.0
	_txt(Vector2(0, y), "CONNEXION DIRECTE (IP)", 11, Color(1, 0.8, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(cx - 150, y + 8, 120, 18), "HEBERGER", "act:host_ip", Color(1, 0.8, 0.5))
	var fr := Rect2(cx - 20, y + 8, 110, 18)
	var over := _hit(fr, "act:ip_field")
	ui.draw_rect(fr, Color(0.1, 0.08, 0.12, 0.95))
	ui.draw_rect(fr, Color(1, 0.85, 0.3) if (ip_focus or over) else Color(0.5, 0.45, 0.4), false, 1.0)
	var shown := ip_text
	if ip_focus and int(mode_t * 2.5) % 2 == 0:
		shown += "_"
	if shown == "":
		_txt(Vector2(fr.position.x + 4, fr.position.y + 12), "adresse IP de l'hote", 8, Color(0.5, 0.5, 0.55))
	else:
		_txt(Vector2(fr.position.x + 4, fr.position.y + 12), shown, 9, Color.WHITE)
	_button(Rect2(cx + 95, y + 8, 60, 18), "REJOINDRE", "act:join_ip", Color(1, 0.8, 0.5))
	_txt(Vector2(0, y + 40), "Cliquez sur la case et tapez l'adresse (CTRL+V pour coller). Port %d (UDP)." % Net.PORT, 8, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if net_msg != "" or net.status != "":
		_txt(Vector2(0, y + 62), net_msg if net_msg != "" else net.status, 10, Color(1, 0.45, 0.35), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(cx - 50, size.y - 32, 100, 18), "RETOUR", "act:back")
