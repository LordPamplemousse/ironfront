class_name TutoDummy
extends PlayerInput
## Mecha d'entraînement du tutoriel : immobile, il vise le joueur ;
## à l'étape de la parade, il s'approche et frappe à intervalles réguliers.

var game
var me: Mech
var swing_t := 1.5
var strafe := false # stand de tir : cible mobile qui va et vient
var t := 0.0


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
	t += delta
	if strafe:
		move = Vector2(1.0 if fmod(t, 5.0) < 2.5 else -1.0, 0)
	if me == null or not is_instance_valid(me.target):
		return
	aim_at = me.target.hurt_center()
	if game.tuto_step == game.TUTO_PARRY_STEP:
		var d := me.dist_to_target()
		if d > me.data.melee_range + 0.5:
			move = Vector2(0, -0.6)
		swing_t -= delta
		if swing_t <= 0.0 and d < me.data.melee_range + 1.5:
			swing_t = 1.8
			melee_pressed = true
