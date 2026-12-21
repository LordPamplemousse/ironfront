class_name PlayerInput
## Lecture des commandes d'un joueur (clavier par touches physiques,
## donc ZQSD sur AZERTY = WASD sur QWERTY, et manette).

var move := Vector2.ZERO
var jump_held := false
var jump_pressed := false
var dash_pressed := false
var slide_held := false
var slide_pressed := false
var melee_pressed := false
var shoot_held := false
var special_pressed := false

var scheme := 0 # 0 = clavier gauche, 1 = clavier droit, -1 = aucun
var pad := -1
var mouse := false
var _prev := {}

# Touches physiques par schéma : [haut, bas, gauche, droite, saut, dash, glissade, mêlée, tir, spécial]
const SCHEMES := [
	[[KEY_W], [KEY_S], [KEY_A], [KEY_D], [KEY_SPACE], [KEY_SHIFT], [KEY_C], [KEY_G], [KEY_F], [KEY_T]],
	[[KEY_UP, KEY_I, KEY_KP_8], [KEY_DOWN, KEY_K, KEY_KP_5], [KEY_LEFT, KEY_J, KEY_KP_4], [KEY_RIGHT, KEY_L, KEY_KP_6],
		[KEY_KP_0, KEY_ENTER, KEY_N], [KEY_KP_ENTER, KEY_H], [KEY_KP_PERIOD, KEY_B], [KEY_KP_2, KEY_O], [KEY_KP_1, KEY_U], [KEY_KP_3, KEY_P]],
]
const NAMES := ["HAUT", "BAS", "GAUCHE", "DROITE", "SAUT", "DASH", "GLISSADE", "MELEE", "TIR", "SPECIAL"]


func _key(i: int) -> bool:
	if scheme < 0:
		return false
	for k in SCHEMES[scheme][i]:
		if Input.is_physical_key_pressed(k):
			return true
	return false


func _btn(b: int) -> bool:
	return pad >= 0 and Input.is_joy_button_pressed(pad, b)


func _axis(a: int) -> float:
	if pad < 0:
		return 0.0
	return Input.get_joy_axis(pad, a)


func _edge(name: String, held: bool) -> bool:
	var was: bool = _prev.get(name, false)
	_prev[name] = held
	return held and not was


func poll(_delta: float) -> void:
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

	jump_held = _key(4) or _btn(JOY_BUTTON_A)
	var dash := _key(5) or _btn(JOY_BUTTON_LEFT_SHOULDER) or _axis(JOY_AXIS_TRIGGER_LEFT) > 0.5
	slide_held = _key(6) or _btn(JOY_BUTTON_B) or _btn(JOY_BUTTON_LEFT_STICK)
	var melee := _key(7) or _btn(JOY_BUTTON_X)
	shoot_held = _key(8) or _btn(JOY_BUTTON_RIGHT_SHOULDER) or _axis(JOY_AXIS_TRIGGER_RIGHT) > 0.5
	var special := _key(9) or _btn(JOY_BUTTON_Y)
	if mouse:
		shoot_held = shoot_held or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		melee = melee or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		special = special or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)

	jump_pressed = _edge("jump", jump_held)
	dash_pressed = _edge("dash", dash)
	slide_pressed = _edge("slide", slide_held)
	melee_pressed = _edge("melee", melee)
	special_pressed = _edge("special", special)


## Noms des touches dans la disposition du clavier de l'utilisateur.
static func key_label(k: int) -> String:
	var kc := DisplayServer.keyboard_get_keycode_from_physical(k)
	var s := OS.get_keycode_string(kc)
	return s.to_upper() if s != "" else OS.get_keycode_string(k)


static func scheme_text(s: int) -> String:
	var lines := []
	for i in NAMES.size():
		var keys := []
		for k in SCHEMES[s][i]:
			keys.append(key_label(k))
		lines.append("%-9s %s" % [NAMES[i], " / ".join(keys)])
	return "\n".join(lines)
