class_name DemoInput
extends PlayerInput
## Hangar : enchaîne les attaques d'un mecha en boucle pour les montrer
## (tir, combo léger, coup lourd, arme 2, spéciale). active = false : immobile.

const STEPS := [
	[0.0, "TIR"], [2.2, "COMBO LEGER"], [4.2, "COUP LOURD"],
	[5.8, "ARME 2"], [7.4, "SPECIALE"], [10.0, ""],
]
const LOOP := 11.5

var active := false
var t := 0.0


func step_name() -> String:
	var n := ""
	for s in STEPS:
		if t >= float(s[0]):
			n = str(s[1])
	return n


func poll(delta: float) -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	jump_held = false
	jump_pressed = false
	dash_pressed = false
	slide_held = false
	slide_pressed = false
	melee_pressed = false
	shoot_held = false
	special_pressed = false
	parry_pressed = false
	lock_pressed = false
	parry_held = false
	heavy_held = false
	heavy_pressed = false
	secondary_pressed = false
	reload_pressed = false
	if not active:
		return
	var t0 := t
	t = fmod(t + delta, LOOP)
	if t < t0:
		t0 = -1.0
	var hit := func(at: float) -> bool: return t0 < at and t >= at
	shoot_held = t < 1.8
	melee_pressed = hit.call(2.3) or hit.call(2.75) or hit.call(3.2)
	heavy_pressed = hit.call(4.3)
	heavy_held = t >= 4.3 and t < 4.9
	secondary_pressed = hit.call(5.9)
	special_pressed = hit.call(7.5)
