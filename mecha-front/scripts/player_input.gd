class_name PlayerInput
## Lecture des commandes d'un joueur (clavier par touches physiques,
## donc ZQSD sur AZERTY = WASD sur QWERTY, souris et manette).
## Visée libre : souris, stick droit, ou touches de visée du joueur 2.

var move := Vector2.ZERO
var look := Vector2.ZERO # rotation de visée de cette frame (radians)
var aim_at := Vector3.INF # IA : point visé directement
var jump_held := false
var jump_pressed := false
var dash_pressed := false
var slide_held := false
var slide_pressed := false
var melee_pressed := false
var shoot_held := false
var special_pressed := false
var parry_pressed := false
var lock_pressed := false
var parry_held := false # parade maintenue = garde
var heavy_held := false # attaque lourde (maintenir = attaque chargée)
var heavy_pressed := false
var secondary_pressed := false
var reload_pressed := false

var scheme := 0 # 0 = clavier gauche + souris, 1 = clavier droit, -1 = aucun
var pad := -1
## Seul joueur sur ce PC (solo, en ligne) : il prend la dernière manette qui
## a servi. Steam peut remplacer la manette physique par une manette
## virtuelle avec un autre numéro : on la suit sans rien régler.
var any_pad := false
var mouse := false
var _prev := {}
var _mouse_acc := Vector2.ZERO

static var mouse_sens := 0.0026
static var stick_sens := 3.2

# Touches physiques : [haut, bas, gauche, droite, saut, dash, glissade, coup léger, tir, spécial,
#                      viser gauche, viser droite, viser haut, viser bas, parade/garde, verrouillage,
#                      coup lourd, arme secondaire, recharger]
## Boutons de souris : codés MOUSE + numéro du bouton, dans les mêmes listes que les touches.
const MOUSE := 1 << 24
const DEFAULTS := [
	[[KEY_W], [KEY_S], [KEY_A], [KEY_D], [KEY_SPACE], [KEY_SHIFT], [KEY_C], [KEY_F, MOUSE + MOUSE_BUTTON_RIGHT],
		[MOUSE + MOUSE_BUTTON_LEFT], [KEY_E],
		[], [], [], [], [KEY_Q, MOUSE + MOUSE_BUTTON_XBUTTON1], [KEY_TAB, MOUSE + MOUSE_BUTTON_MIDDLE], [KEY_R],
		[KEY_G, MOUSE + MOUSE_BUTTON_XBUTTON2], [KEY_T]],
	[[KEY_UP], [KEY_DOWN], [KEY_LEFT], [KEY_RIGHT],
		[KEY_KP_0], [KEY_KP_ENTER], [KEY_KP_PERIOD], [KEY_KP_1], [KEY_KP_2], [KEY_KP_3],
		[KEY_KP_4], [KEY_KP_6], [KEY_KP_8], [KEY_KP_5], [KEY_KP_7], [KEY_KP_9], [KEY_KP_ADD], [KEY_KP_SUBTRACT], [KEY_KP_DIVIDE]],
]
## Touches en vigueur (modifiables dans l'écran COMMANDES, sauvegardées).
static var SCHEMES: Array = DEFAULTS.duplicate(true)

## Manettes : un jeu de boutons par manette (MANETTE 1 à 4 = ordre de branchement).
## Code >= PAD_AXIS : gâchette analogique (axe = code - PAD_AXIS).
const PAD_AXIS := 100
const PAD_ACTIONS := [4, 5, 6, 7, 8, 9, 14, 15, 16, 17, 18]
const PAD_DEFAULT := {
	4: [JOY_BUTTON_A], 5: [JOY_BUTTON_LEFT_SHOULDER], 6: [JOY_BUTTON_LEFT_STICK],
	7: [JOY_BUTTON_X], 8: [PAD_AXIS + JOY_AXIS_TRIGGER_RIGHT], 9: [JOY_BUTTON_RIGHT_SHOULDER],
	14: [JOY_BUTTON_B], 15: [JOY_BUTTON_RIGHT_STICK], 16: [JOY_BUTTON_Y],
	17: [PAD_AXIS + JOY_AXIS_TRIGGER_LEFT], 18: [JOY_BUTTON_DPAD_UP]}
static var PAD_BINDS: Array = [PAD_DEFAULT.duplicate(true), PAD_DEFAULT.duplicate(true), PAD_DEFAULT.duplicate(true), PAD_DEFAULT.duplicate(true)]

const NAMES := ["AVANCER", "RECULER", "GAUCHE", "DROITE", "SAUT/BOOST", "DASH", "GLISSADE", "COUP LEGER", "TIR", "SPECIAL",
	"VISER G", "VISER D", "VISER H", "VISER B", "PARADE/GARDE", "VERROUILLER", "COUP LOURD", "ARME 2", "RECHARGER"]


func add_mouse(rel: Vector2) -> void:
	if mouse:
		_mouse_acc += rel


func _key(i: int) -> bool:
	if scheme < 0:
		return false
	for k in SCHEMES[scheme][i]:
		if k >= MOUSE:
			if mouse and Input.is_mouse_button_pressed(k - MOUSE):
				return true
		elif Input.is_physical_key_pressed(k):
			return true
	return false


func _btn(b: int) -> bool:
	return pad >= 0 and Input.is_joy_button_pressed(pad, b)


## Action i sur la manette de ce joueur, d'après les boutons choisis pour elle.
func _padb(i: int) -> bool:
	if pad < 0:
		return false
	var slot := Input.get_connected_joypads().find(pad)
	var binds: Dictionary = PAD_BINDS[slot] if slot >= 0 and slot < 4 else PAD_DEFAULT
	for c in binds.get(i, []):
		if c >= PAD_AXIS:
			if Input.get_joy_axis(pad, c - PAD_AXIS) > 0.5:
				return true
		elif Input.is_joy_button_pressed(pad, c):
			return true
	return false


func _axis(a: int) -> float:
	if pad < 0:
		return 0.0
	return Input.get_joy_axis(pad, a)


func _edge(name: String, held: bool) -> bool:
	var was: bool = _prev.get(name, false)
	_prev[name] = held
	return held and not was


func _follow_pad() -> void:
	var list := Input.get_connected_joypads()
	for d in list:
		for b in 16:
			if Input.is_joy_button_pressed(d, b):
				pad = d
				return
		for ax in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			if absf(Input.get_joy_axis(d, ax)) > 0.5:
				pad = d
				return
	if not pad in list:
		pad = list[0] if list.size() > 0 else -1


func poll(delta: float) -> void:
	if any_pad:
		_follow_pad()
	var m := Vector2(
		float(_key(3)) - float(_key(2)),
		float(_key(1)) - float(_key(0)))
	var stick := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	if stick.length() > 0.25:
		m += stick
	if _btn(JOY_BUTTON_DPAD_LEFT): m.x -= 1
	if _btn(JOY_BUTTON_DPAD_RIGHT): m.x += 1
	if _btn(JOY_BUTTON_DPAD_UP): m.y -= 1
	if _btn(JOY_BUTTON_DPAD_DOWN): m.y += 1
	move = m.limit_length(1.0)

	# Visée
	var lk := _mouse_acc * mouse_sens
	_mouse_acc = Vector2.ZERO
	var rs := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.18:
		rs = rs * (rs.length() - 0.18) / (0.82 * rs.length())
		lk += rs * absf(rs.length()) * stick_sens * delta * 1.4
	var kl := Vector2(float(_key(11)) - float(_key(10)), float(_key(13)) - float(_key(12)))
	lk += kl * 2.4 * delta
	look = lk

	jump_held = _key(4) or _padb(4)
	var dash := _key(5) or _padb(5)
	var parry := _key(14) or _padb(14)
	slide_held = _key(6) or _padb(6)
	var melee := _key(7) or _padb(7)
	var lock := _key(15) or _padb(15)
	shoot_held = _key(8) or _padb(8)
	var special := _key(9) or _padb(9)
	heavy_held = _key(16) or _padb(16)
	var second := _key(17) or _padb(17)
	parry_held = parry

	jump_pressed = _edge("jump", jump_held)
	dash_pressed = _edge("dash", dash)
	slide_pressed = _edge("slide", slide_held)
	melee_pressed = _edge("melee", melee)
	special_pressed = _edge("special", special)
	parry_pressed = _edge("parry", parry)
	lock_pressed = _edge("lock", lock)
	heavy_pressed = _edge("heavy", heavy_held)
	secondary_pressed = _edge("second", second)
	reload_pressed = _edge("reload", _key(18) or _padb(18))


## Commandes de cette image, pour l'enregistrement (rejeu, et plus tard le réseau).
func to_frame() -> Array:
	return [move.x, move.y, look.x, look.y, aim_at.x, aim_at.y, aim_at.z,
		int(jump_held) | int(jump_pressed) << 1 | int(dash_pressed) << 2 | int(slide_held) << 3
		| int(slide_pressed) << 4 | int(melee_pressed) << 5 | int(shoot_held) << 6
		| int(special_pressed) << 7 | int(parry_pressed) << 8 | int(lock_pressed) << 9
		| int(parry_held) << 10 | int(heavy_held) << 11 | int(heavy_pressed) << 12
		| int(secondary_pressed) << 13 | int(reload_pressed) << 14]


func from_frame(f: Array) -> void:
	move = Vector2(f[0], f[1])
	look = Vector2(f[2], f[3])
	aim_at = Vector3(f[4], f[5], f[6])
	var b: int = f[7]
	jump_held = b & 1 != 0
	jump_pressed = b & 2 != 0
	dash_pressed = b & 4 != 0
	slide_held = b & 8 != 0
	slide_pressed = b & 16 != 0
	melee_pressed = b & 32 != 0
	shoot_held = b & 64 != 0
	special_pressed = b & 128 != 0
	parry_pressed = b & 256 != 0
	lock_pressed = b & 512 != 0
	parry_held = b & 1024 != 0
	heavy_held = b & 2048 != 0
	heavy_pressed = b & 4096 != 0
	secondary_pressed = b & 8192 != 0
	reload_pressed = b & 16384 != 0


static func reset_binds() -> void:
	SCHEMES = DEFAULTS.duplicate(true)
	for k in 4:
		PAD_BINDS[k] = PAD_DEFAULT.duplicate(true)


## Manette « slot » : le bouton c devient celui de l'action i (un bouton par action ;
## pris ailleurs sur la même manette, il y est retiré). c < 0 : action sans bouton.
static func set_pad_bind(slot: int, i: int, c: int) -> void:
	var b: Dictionary = PAD_BINDS[slot]
	if c >= 0:
		for j in b.keys():
			b[j] = (b[j] as Array).filter(func(x): return x != c)
	b[i] = [c] if c >= 0 else []


static func pads_to_save() -> Array:
	return PAD_BINDS.duplicate(true)


static func pads_from_save(v) -> void:
	if typeof(v) != TYPE_ARRAY or v.size() != 4:
		return
	for k in 4:
		if typeof(v[k]) == TYPE_DICTIONARY:
			var d := PAD_DEFAULT.duplicate(true)
			for key in v[k].keys():
				d[int(key)] = v[k][key]
			PAD_BINDS[k] = d


## Nom d'un bouton de manette (Xbox / PlayStation).
static func pad_label(c: int, ps: Variant = null) -> String:
	if ps is bool:
		var pl: bool = ps
		var named := {JOY_BUTTON_A: ["A", "CROIX"], JOY_BUTTON_B: ["B", "ROND"], JOY_BUTTON_X: ["X", "CARRE"], JOY_BUTTON_Y: ["Y", "TRIANGLE"],
			JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1"], PAD_AXIS + JOY_AXIS_TRIGGER_LEFT: ["LT", "L2"],
			PAD_AXIS + JOY_AXIS_TRIGGER_RIGHT: ["RT", "R2"], JOY_BUTTON_BACK: ["VIEW", "SHARE"], JOY_BUTTON_START: ["MENU", "OPTIONS"]}
		if named.has(c):
			return named[c][1 if pl else 0]
	if c >= PAD_AXIS:
		return "RT / R2" if c - PAD_AXIS == JOY_AXIS_TRIGGER_RIGHT else "LT / L2"
	match c:
		JOY_BUTTON_A: return "A / CROIX"
		JOY_BUTTON_B: return "B / ROND"
		JOY_BUTTON_X: return "X / CARRE"
		JOY_BUTTON_Y: return "Y / TRIANGLE"
		JOY_BUTTON_LEFT_SHOULDER: return "LB / L1"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB / R1"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_DPAD_UP: return "CROIX HAUT"
		JOY_BUTTON_DPAD_DOWN: return "CROIX BAS"
		JOY_BUTTON_DPAD_LEFT: return "CROIX GAUCHE"
		JOY_BUTTON_DPAD_RIGHT: return "CROIX DROITE"
		JOY_BUTTON_BACK: return "SELECT"
		JOY_BUTTON_START: return "START"
		JOY_BUTTON_GUIDE: return "GUIDE"
		JOY_BUTTON_MISC1: return "PARTAGE"
		JOY_BUTTON_TOUCHPAD: return "PAVE TACTILE"
	return "BOUTON %d" % c


## Une touche et un bouton de souris au plus par action : la nouvelle touche
## remplace l'ancienne touche (le bouton de souris reste), et inversement.
## Une touche déjà prise par une autre action du même joueur lui est retirée.
static func set_bind(s: int, i: int, k: int) -> void:
	if k == 0:
		SCHEMES[s][i] = []
		return
	for j in SCHEMES[s].size():
		SCHEMES[s][j] = SCHEMES[s][j].filter(func(x): return x != k)
	var is_mouse := k >= MOUSE
	var keep: Array = SCHEMES[s][i].filter(func(x): return (x >= MOUSE) != is_mouse)
	keep.append(k)
	SCHEMES[s][i] = keep


static func binds_to_save() -> Array:
	return SCHEMES.duplicate(true)


static func binds_from_save(v) -> void:
	if typeof(v) != TYPE_ARRAY or v.size() != DEFAULTS.size():
		return
	for s in v.size():
		if typeof(v[s]) != TYPE_ARRAY or v[s].size() != NAMES.size():
			return
	SCHEMES = v.duplicate(true)


## Noms des touches dans la disposition du clavier de l'utilisateur.
static func key_label(k: int) -> String:
	if k >= MOUSE:
		match k - MOUSE:
			MOUSE_BUTTON_LEFT: return "CLIC G"
			MOUSE_BUTTON_RIGHT: return "CLIC D"
			MOUSE_BUTTON_MIDDLE: return "CLIC MOLETTE"
			MOUSE_BUTTON_XBUTTON1: return "SOURIS 4"
			MOUSE_BUTTON_XBUTTON2: return "SOURIS 5"
		return "SOURIS %d" % (k - MOUSE)
	if k >= KEY_KP_MULTIPLY and k <= KEY_KP_9:
		return OS.get_keycode_string(k).to_upper() # pavé numérique : nom fixe
	var kc := DisplayServer.keyboard_get_keycode_from_physical(k)
	var s := OS.get_keycode_string(kc)
	return s.to_upper() if s != "" else OS.get_keycode_string(k)


static func scheme_text(s: int) -> String:
	var lines := []
	for i in NAMES.size():
		if s == 0 and i >= 10 and i <= 13:
			if i == 10:
				lines.append("VISER : SOURIS")
			continue
		var keys := []
		for k in SCHEMES[s][i]:
			keys.append(key_label(k))
		if keys.is_empty():
			keys.append("CLIC G" if i == 8 else ("SOURIS" if i >= 10 and i < 14 else "-"))
		lines.append("%s : %s" % [NAMES[i], " / ".join(keys)])
	if s == 0:
		lines.append("SOURIS : CLIC D coup leger,")
		lines.append("  molette verrouiller,")
		lines.append("  boutons lateraux parade / arme 2")
	return "\n".join(lines)
