extends Node
## Mecha Front : menus, écran partagé, caméras, manches et interface.

const ROUND_TIME := 99.0
const WINS_NEEDED := 2
const P_COLORS := [Color(1.0, 0.6, 0.15), Color(0.3, 0.8, 1.0)]
const DIFF_NAMES := ["FACILE", "NORMALE", "DIFFICILE"]
const DIFF_LEVEL := [0.15, 0.55, 0.95]
const MENU := ["1 JOUEUR  -  CONTRE L'IA", "2 JOUEURS  -  ECRAN PARTAGE", "IA : %s", "COMMANDES", "QUITTER"]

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
var sel := [[0, 0], [2, 3]] # [famille, classe] par joueur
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
var _axis_latch := {}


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
	_go_title()


# ================================================================ vues

func _set_views(n: int) -> void:
	for v in views:
		v.cont.queue_free()
	views.clear()
	for i in n:
		var c := SubViewportContainer.new()
		c.stretch = true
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
		views.append({"cont": c, "vp": vp, "cam": cam, "follow": i, "yaw": 0.0, "pos": Vector3.ZERO, "shake": 0.0, "kick": 0.0, "snap": true})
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
		if mode in ["title", "controls"]:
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
		var t := m.target
		var dir := m.to_target_flat()
		var want := atan2(dir.x, dir.z)
		if v.snap:
			v.yaw = want
		v.yaw = lerp_angle(v.yaw, want, clampf(7.0 * delta, 0.0, 1.0))
		var fwd := Vector3(sin(v.yaw), 0, cos(v.yaw))
		var right := fwd.cross(Vector3.UP)
		var anchor := m.global_position + Vector3.UP * 2.4
		var desired := anchor - fwd * 7.0 + Vector3.UP * 1.5 + right * 1.3
		var q := PhysicsRayQueryParameters3D.create(anchor, desired, 1)
		var hit := m.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			desired = hit.position + (anchor - hit.position).normalized() * 0.5
		if v.snap:
			v.pos = desired
			v.snap = false
		v.pos = v.pos.lerp(desired, clampf(14.0 * delta, 0.0, 1.0))
		var look := anchor + fwd * 6.0 + right * 0.6
		if is_instance_valid(t):
			look.y += clampf((t.global_position.y - m.global_position.y) * 0.5, -4.0, 6.0)
		# Recul du tir : la caméra est projetée en arrière et le viseur saute.
		var kick: float = v.kick * v.kick
		cam.global_position = v.pos + shake - fwd * kick * 1.2 + Vector3.UP * kick * 0.3
		cam.look_at(look + shake * 0.5 + Vector3.UP * kick * 2.2)
		var fast := m.state in ["dash", "slide", "charge"]
		cam.fov = lerpf(cam.fov, 82.0 if fast else 72.0, clampf(8.0 * delta, 0.0, 1.0)) + kick * 1.5


# ================================================================ services pour les mechas

func spawn_projectile(owner: Mech, kind: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	var p := Projectile.new()
	world.add_child(p)
	p.setup(self, owner, kind, pos, v, dmg)


## Une pièce vient d'être arrachée : message pour la victime et l'attaquant.
func part_event(m: Mech, part: String) -> void:
	var i := mechs.find(m)
	if i < 0 or mode in ["title", "controls", "select"]:
		return
	var mine := ""
	var theirs := ""
	match part:
		"legless":
			mine = "PLUS DE JAMBES !\nMODE TOURELLE : DEGATS +30%"
			theirs = "ENNEMI IMMOBILISE\n...MAIS TOUJOURS DANGEREUX"
		"overheat":
			mine = "SURCHAUFFE !"
		_:
			var info: Array = MechData.PARTS[part]
			mine = "%s DETRUIT\n%s" % [info[1], info[2]]
			theirs = "%s ENNEMI ARRACHE !" % info[1]
	events[i] = [mine, 2.5]
	if theirs != "":
		events[1 - i] = [theirs, 2.0]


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


func hitstop(t: float) -> void:
	if Engine.time_scale < 0.9:
		return
	Engine.time_scale = 0.03
	get_tree().create_timer(t, true, false, true).timeout.connect(_end_hitstop)


func _end_hitstop() -> void:
	if mode != "ko":
		Engine.time_scale = 1.0


var hit_log := {}


func on_hit(m: Mech, dmg: float) -> void:
	if OS.is_debug_build() and m.target:
		var key: String = m.target.id + ":" + m.target.state
		hit_log[key] = hit_log.get(key, 0.0) + dmg
	var i := mechs.find(m)
	if i < 0:
		return
	chain[i] = chain[i] + 1 if chain_t[i] > 0.0 else 1
	chain_t[i] = 1.1


func on_mech_died(m: Mech) -> void:
	sfx.play("ko")
	var loser := mechs.find(m)
	var w := 1 - loser
	if mode in ["title", "controls"]:
		get_tree().create_timer(2.5).timeout.connect(_demo_reset)
		return
	if mode != "fight":
		return
	_end_round(w, "K.O. !")


func _demo_reset() -> void:
	if mode in ["title", "controls"]:
		_reset_positions()


func _end_round(w: int, msg: String) -> void:
	fighting = false
	last_winner = w
	if w >= 0:
		wins[w] += 1
	_set_mode("ko")
	message = msg
	sub_message = ("%s REMPORTE LA MANCHE" % _pname(w)) if w >= 0 else "EGALITE"
	msg_t = 99.0
	Engine.time_scale = 0.25
	get_tree().create_timer(1.2, true, false, true).timeout.connect(_normal_speed)


func _normal_speed() -> void:
	Engine.time_scale = 1.0


func _pname(i: int) -> String:
	if i < 0 or i >= mechs.size():
		return ""
	var who := "J%d" % (i + 1)
	if not versus and i == 1:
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
	Engine.time_scale = 1.0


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
	_set_mode("title")
	sfx.db_offset = -14.0
	_set_views(1)
	var fams: Array = MechData.FAMILIES.duplicate()
	fams.shuffle()
	var a := AIInput.new()
	var b := AIInput.new()
	a.level = 0.7
	b.level = 0.7
	_make_mechs([[fams[0], MechData.CLASSES.pick_random()], [fams[1], MechData.CLASSES.pick_random()]], [a, b])
	fighting = true
	message = ""


func _go_select() -> void:
	_set_mode("select")
	sfx.db_offset = 0.0
	ready_p = [false, false]
	ai_pick = [randi() % 3, randi() % 6]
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
		out.append([MechData.FAMILIES[s[0]], MechData.CLASSES[s[1]]])
	return out


func _start_match() -> void:
	sfx.db_offset = 0.0
	events = [["", 0.0], ["", 0.0]]
	var ids := _picked_ids()
	var pads := Input.get_connected_joypads()
	var in1 := PlayerInput.new()
	in1.scheme = 0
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
		in1.mouse = true
		if pads.size() >= 1:
			in1.pad = pads[0]
		in2 = AIInput.new()
		(in2 as AIInput).level = DIFF_LEVEL[difficulty]
	_set_views(2 if versus else 1)
	_make_mechs(ids, [in1, in2])
	wins = [0, 0]
	round_n = 1
	_start_round()


func _start_round() -> void:
	_reset_positions()
	fx.clear()
	timer = ROUND_TIME
	fighting = false
	_set_mode("intro")
	message = "MANCHE %d" % round_n
	sub_message = ""
	msg_t = 99.0
	sfx.play("ok")


func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.001)
	if paused:
		rd = 0.0
	mode_t += rd
	msg_t -= rd
	for i in 2:
		events[i][1] -= rd
		chain_t[i] -= delta
		if i < mechs.size():
			var r: float = mechs[i].hp / mechs[i].max_hp
			hp_show[i] = r if r > hp_show[i] else move_toward(hp_show[i], r, rd * 0.5)
	match mode:
		"intro":
			if mode_t > 1.3 and message != "COMBAT !":
				message = "COMBAT !"
				msg_t = 0.8
				fighting = true
				sfx.play("fight")
				_set_mode("fight")
		"fight":
			if not paused:
				timer -= delta
			if timer <= 0.0:
				timer = 0.0
				var r0 := mechs[0].hp / mechs[0].max_hp
				var r1 := mechs[1].hp / mechs[1].max_hp
				_end_round(-1 if is_equal_approx(r0, r1) else (0 if r0 > r1 else 1), "TEMPS ECOULE")
		"ko":
			if mode_t > 2.8:
				if last_winner >= 0 and wins[last_winner] >= WINS_NEEDED:
					_set_mode("result")
					message = "%s GAGNE !" % _pname(last_winner)
					sub_message = "ENTREE : REVANCHE    ECHAP : MENU"
					msg_t = 999.0
					sfx.play("fight")
				else:
					round_n += 1
					_start_round()
	_update_cams(rd if paused else delta)
	ui.queue_redraw()


# ================================================================ entrées des menus

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e.physical_keycode)
	elif e is InputEventJoypadButton and e.pressed:
		_pad_button(e.device, e.button_index)
	elif e is InputEventJoypadMotion:
		_pad_axis(e.device, e.axis, e.axis_value)


func _key(k: int) -> void:
	var p := -1
	var a := ""
	match k:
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
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if a != "":
		_action(a, p)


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
			if a == "up":
				menu_i = (menu_i + MENU.size() - 1) % MENU.size()
				sfx.play("menu")
			elif a == "down":
				menu_i = (menu_i + 1) % MENU.size()
				sfx.play("menu")
			elif menu_i == 2 and a in ["left", "right", "ok"]:
				difficulty = (difficulty + (2 if a == "left" else 1)) % 3
				sfx.play("menu")
			elif a == "ok":
				sfx.play("ok")
				match menu_i:
					0:
						versus = false
						_go_select()
					1:
						versus = true
						_go_select()
					3:
						_set_mode("controls")
					4:
						get_tree().quit()
		"controls":
			if a in ["ok", "back", "back_pad", "quit"]:
				_set_mode("title")
				sfx.play("menu")
		"select":
			var who := p
			if not versus or who < 0:
				who = 0 if not versus else maxi(p, 0)
			if a in ["left", "right", "up", "down"]:
				if not ready_p[who]:
					if a == "left" or a == "right":
						sel[who][0] = (sel[who][0] + (2 if a == "left" else 1)) % 3
					else:
						sel[who][1] = (sel[who][1] + (5 if a == "up" else 1)) % 6
					sfx.play("menu")
					_make_preview()
			elif a == "ok":
				ready_p[who] = true
				sfx.play("ok")
				if ready_p[0] and (ready_p[1] or not versus):
					_start_match()
			elif a in ["back", "back_pad", "quit"]:
				if ready_p[who]:
					ready_p[who] = false
				else:
					_go_title()
				sfx.play("menu")
		"result":
			if a == "ok":
				_start_match()
			elif a in ["back", "back_pad", "quit"]:
				_go_title()


# ================================================================ dessin de l'interface

func _txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ui.draw_string_outline(font, pos, s, align, width, size, 3, Color(0, 0, 0, 0.9))
	ui.draw_string(font, pos, s, align, width, size, col)


func _bar(r: Rect2, v: float, ghost: float, col: Color) -> void:
	ui.draw_rect(r.grow(1), Color(0, 0, 0, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ghost, 0, 1), r.size.y)), Color(1, 1, 1, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), col)
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), 1)), col.lightened(0.4))


func _draw_ui() -> void:
	var size := ui.get_viewport_rect().size
	match mode:
		"title": _draw_title(size)
		"controls": _draw_controls(size)
		"select": _draw_select(size)
		_: _draw_hud(size)
	if msg_t > 0.0 and message != "" and mode not in ["title", "controls", "select"]:
		var pulse := 1.0 + 0.06 * sin(mode_t * 12.0)
		_txt(Vector2(0, size.y * 0.42), message, int(34 * pulse), Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if sub_message != "":
			_txt(Vector2(0, size.y * 0.42 + 22), sub_message, 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if paused:
		ui.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		_txt(Vector2(0, size.y * 0.42), "PAUSE", 32, Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(0, size.y * 0.42 + 22), "ECHAP / START : REPRENDRE      RETOUR ARRIERE / SELECT : MENU", 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_title(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.05, 0.02, 0.06, 0.35))
	var y := 70.0
	_txt(Vector2(3, y + 3), "MECHA FRONT", 46, Color(0.5, 0.1, 0.05), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, y), "MECHA FRONT", 46, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, y + 18), "BIOMECANIQUE  //  ELECTRIQUE  //  THERMIQUE", 10, Color(0.85, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for i in MENU.size():
		var s: String = MENU[i]
		if i == 2:
			s = s % DIFF_NAMES[difficulty]
		var sel_i := i == menu_i
		var col := Color(1, 0.85, 0.3) if sel_i else Color(0.8, 0.78, 0.85)
		if sel_i:
			s = "> " + s + " <"
		_txt(Vector2(0, 140 + i * 18), s, 13 if sel_i else 12, col, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, size.y - 8), "HAUT/BAS + ENTREE (OU MANETTE)   -   F11 : PLEIN ECRAN", 9, Color(0.7, 0.65, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_controls(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.02, 0.05, 0.85))
	_txt(Vector2(0, 26), "COMMANDES", 24, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var cols := [["JOUEUR 1 (clavier gauche)", PlayerInput.scheme_text(0) + "\n(solo : souris G tir, D melee)"],
		["JOUEUR 2 (clavier droit)", PlayerInput.scheme_text(1)],
		["MANETTE", "STICK G   deplacement\nA         saut\nLB / LT   dash\nB         glissade\nX         melee\nRB / RT   tir\nY         special\nSTART     pause"]]
	for i in 3:
		var x := 10.0 + i * (size.x - 20.0) / 3.0
		_txt(Vector2(x, 50), cols[i][0], 10, P_COLORS[i % 2] if i < 2 else Color(0.7, 1, 0.5))
		var ly := 64.0
		for line in str(cols[i][1]).split("\n"):
			_txt(Vector2(x, ly), line, 9, Color(0.9, 0.9, 0.95))
			ly += 11.0
	var tips := ["Dash = invulnerable un court instant. Saut pendant un dash = dash-saut avec elan.",
		"Glissade : passe sous les tirs ! Saut pendant la glissade = saut glisse rapide.",
		"Double saut, saut mural contre les murs et piliers. Glissade en l'air = plongeon.",
		"Melee en l'air = ecrasement au sol. Melee x3 = combo, le 3e coup projette.",
		"Visee automatique : la camera reste toujours verrouillee sur l'adversaire.",
		"Visez les pieces : tete, bras, jambes, torse, reacteur (de dos) s'arrachent."]
	for i in tips.size():
		_txt(Vector2(0, 186 + i * 12), tips[i], 9, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, size.y - 6), "ENTREE / ECHAP : RETOUR", 9, Color(0.7, 0.65, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_select(size: Vector2) -> void:
	_txt(Vector2(0, 20), "CHOIX DU MECHA", 20, Color(1, 0.6, 0.15), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for p in 2:
		var x := 8.0 if p == 0 else size.x - 160.0
		var s: Array = sel[p] if (p == 0 or versus) else ai_pick
		var d: Dictionary = MechData.make(MechData.FAMILIES[s[0]], MechData.CLASSES[s[1]])
		var col: Color = P_COLORS[p]
		var human := p == 0 or versus
		var label := "J%d" % (p + 1) if human else "IA (%s)" % DIFF_NAMES[difficulty]
		ui.draw_rect(Rect2(x - 4, 28, 160, 214), Color(0, 0, 0, 0.62))
		ui.draw_rect(Rect2(x - 4, 28, 160, 2), col)
		_txt(Vector2(x, 40), label, 9, col)
		_txt(Vector2(x, 54), ("< %s >" if human else "%s") % d.family_name, 12, d.glow)
		_txt(Vector2(x, 64), str(d.style), 8, Color(0.75, 0.75, 0.8))
		_txt(Vector2(x, 80), ("^ %s v" if human else "%s") % d.class_title, 13, Color.WHITE)
		_txt(Vector2(x, 90), "%s : %s" % [d.role, d.arms], 8, Color(1, 0.8, 0.5))
		var by := 98.0
		for k in d.bars:
			_txt(Vector2(x, by + 6), k, 8, Color(0.8, 0.8, 0.85))
			for b in 5:
				ui.draw_rect(Rect2(x + 54 + b * 18, by, 15, 6), col if b < d.bars[k] else Color(0.25, 0.22, 0.28))
			by += 10.0
		var dy := by + 8.0
		for line in str(d.desc).split("\n"):
			_txt(Vector2(x, dy), line, 8, Color(0.85, 0.85, 0.9))
			dy += 9.0
		_txt(Vector2(x, dy + 5), "SPECIAL : " + d.special_name, 9, d.glow)
		dy += 14.0
		for line in str(d.special_desc).split("\n"):
			_txt(Vector2(x, dy + 4), line, 8, Color(0.75, 0.9, 0.75))
			dy += 9.0
		if ready_p[p]:
			_txt(Vector2(x, 238), "PRET !", 12, Color(0.5, 1, 0.4))
	var hint := "J1 : Q/D famille, Z/S classe, ESPACE    J2 : FLECHES + ENTREE" if versus else "GAUCHE/DROITE : FAMILLE   HAUT/BAS : CLASSE   ENTREE : COMBAT"
	_txt(Vector2(0, size.y - 6), hint, 8, Color(0.8, 0.75, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x)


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
		var k := clampf(m.part_hp[p] / full, 0.0, 1.0)
		c = Color(0.95, 0.2, 0.1).lerp(Color(1, 0.85, 0.2), clampf(k * 2.0, 0, 1)).lerp(PART_COLOR_OK, clampf(k * 2.0 - 1.0, 0, 1))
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
		# Radar perturbé (tête arrachée ou brouillage) : neige et lignes parasites
		if m.radar_down() and not m.dead:
			var strength := 1.0 if m.jam_t > 0.0 else 0.45
			for k in int(40 * strength):
				var yy := randf() * size.y
				ui.draw_rect(Rect2(x0 + randf() * w, yy, randf_range(4, 40), 1), Color(1, 1, 1, randf_range(0.05, 0.3) * strength))
			if randf() < 0.15 * strength:
				ui.draw_rect(Rect2(x0, randf() * size.y, w, randf_range(2, 10)), Color(0.6, 0.9, 1, 0.15))
		# Réticule de verrouillage (tremble si le radar est HS)
		if is_instance_valid(e) and not e.dead and not cam.is_position_behind(e.hurt_center()):
			var sp := cam.unproject_position(e.hurt_center()) + Vector2(x0, 0)
			if m.radar_down():
				sp += Vector2(randf_range(-14, 14), randf_range(-10, 10))
			var r := 9.0 + 2.0 * sin(mode_t * 8.0)
			if not (m.radar_down() and randf() < 0.3):
				var pts := PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0), sp + Vector2(0, -r)])
				ui.draw_polyline(pts, Color(1, 0.2, 0.15, 0.9), 1.0)
				ui.draw_rect(Rect2(sp - Vector2(1, 1), Vector2(2, 2)), Color(1, 0.3, 0.2))
		# Nom, manches gagnées, schémas des pièces (le sien et celui de l'ennemi)
		var who := "J%d" % (i + 1) if (versus or i == 0) else "IA"
		_txt(Vector2(x0 + 6, 13), "%s %s" % [who, m.data.name], 10, col)
		for k in WINS_NEEDED:
			ui.draw_rect(Rect2(x0 + 7 + k * 9, 17, 7, 7), Color(1, 0.85, 0.3) if wins[i] > k else Color(0.15, 0.12, 0.18))
		_draw_parts(m, Vector2(x0 + 8, 36), 2.0, "VOUS", col)
		_draw_parts(e, Vector2(x0 + w - 40, 22), 2.0, "ENNEMI", Color(1, 0.5, 0.45))
		# Bas : dash, munitions, énergie, spéciale
		var by := size.y - 24.0
		_txt(Vector2(x0 + 6, by - 2), "DASH", 8, Color(0.85, 0.85, 0.9))
		for k in int(m.data.dashes):
			var dc: Color = m.data.glow if k < m.dashes else Color(0.2, 0.2, 0.25)
			if m.dash_lock > 0.0:
				dc = Color(0.5, 0.1, 0.1)
			ui.draw_rect(Rect2(x0 + 30 + k * 12, by - 8, 9, 6), dc)
		if m.lost.has("arm_r"):
			_txt(Vector2(x0 + 6, by + 10), "LAME SECONDAIRE (TIR)", 8, Color(1, 0.7, 0.4))
		elif m.cls == "vanguard":
			_txt(Vector2(x0 + 6, by + 10), "BOUCLIER (TIR) : PARER", 8, Color(0.85, 0.85, 0.9) if not m.blocking else m.data.glow)
		elif m.reload_t > 0.0:
			var rr: float = 1.0 - m.reload_t / m.data.reload
			var rc := Color(1, 0.4, 0.3) if int(mode_t * 5) % 2 == 0 else Color(1, 0.85, 0.4)
			_txt(Vector2(x0 + 6, by + 10), "BROUILLE" if m.jam_t > 0.0 else "RECHARGE", 8, rc)
			_bar(Rect2(x0 + 52, by + 4, w * 0.25, 4), rr, rr, Color(1, 0.6, 0.2))
		else:
			_txt(Vector2(x0 + 6, by + 10), "CHARGEUR", 8, Color(0.85, 0.85, 0.9))
			var mag: int = m.data.mag
			var pw := clampf(w * 0.3 / mag, 2.0, 9.0)
			for k in mag:
				ui.draw_rect(Rect2(x0 + 52 + k * (pw + 1.0), by + 3, pw, 7), m.data.glow if k < m.ammo else Color(0.2, 0.2, 0.25))
		var gy := by - 14.0
		if m.id == "therm":
			var hc := Color(1, 0.3, 0.05) if m.heat >= 60.0 else Color(1, 0.7, 0.2)
			_txt(Vector2(x0 + 6, gy), "CHALEUR", 8, Color(0.85, 0.85, 0.9))
			_bar(Rect2(x0 + 52, gy - 5, w * 0.25, 4), m.heat / 100.0, m.heat / 100.0, hc)
			gy -= 11.0
		if m.lost.has("reactor"):
			var ec := Color(0.4, 0.8, 1) if m.energy > 30.0 else Color(1, 0.3, 0.2)
			_txt(Vector2(x0 + 6, gy), "ENERGIE", 8, ec)
			_bar(Rect2(x0 + 52, gy - 5, w * 0.25, 4), m.energy / 100.0, m.energy / 100.0, ec)
		var sp_ready := m.special_cd <= 0.0 and m.jam_t <= 0.0
		var sx := x0 + w - 6 - 76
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
		elif m.frenzy_t > 0.0:
			st = "FRENESIE !"
		elif m.jam_t > 0.5:
			st = "SYSTEMES BROUILLES"
		elif m.id == "therm" and m.heat >= 60.0:
			st = "CHALEUR : DEGATS +30%"
		elif m.stun_t > 0.0:
			st = "SONNE"
		elif m.poison > 0.0:
			st = "EMPOISONNE"
		elif m.burn > 0.0:
			st = "EN FEU"
		if st != "":
			var blink := Color(1, 0.5, 0.2) if int(mode_t * 6) % 2 == 0 else Color(1, 1, 0.5)
			var lines := st.split("\n")
			for li in lines.size():
				_txt(Vector2(x0, size.y - 60 + li * 11), lines[li], 10, blink, HORIZONTAL_ALIGNMENT_CENTER, w)
	if n > 1:
		ui.draw_rect(Rect2(size.x / 2 - 1, 0, 2, size.y), Color(0, 0, 0))
	# Chrono
	var tc := Color(1, 1, 1) if timer > 10.0 else Color(1, 0.3, 0.2)
	ui.draw_rect(Rect2(size.x / 2 - 14, 0, 28, 18), Color(0, 0, 0, 0.75))
	_txt(Vector2(size.x / 2 - 14, 14), "%02d" % ceili(timer), 14, tc, HORIZONTAL_ALIGNMENT_CENTER, 28)
