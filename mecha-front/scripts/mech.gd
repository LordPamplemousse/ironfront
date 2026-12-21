class_name Mech
extends CharacterBody3D
## Un mecha : déplacements nerveux (dash, double saut, saut mural, glissade,
## plongeon), corps à corps en combo, tir et capacité spéciale.

const GRAVITY := 36.0
const GROUND_ACCEL := 95.0
const AIR_ACCEL := 38.0
const DASH_TIME := 0.17
const DASH_RECHARGE := 0.85
const SLIDE_TIME := 0.7
const COYOTE := 0.1
const BUFFER := 0.13

var game
var id := ""
var data: Dictionary
var player_index := 0
var input: PlayerInput
var target: Mech

var max_hp := 1000.0
var hp := 1000.0
var dead := false
var state := "move"
var state_t := 0.0
var invuln := 0.0
var stun_t := 0.0
var poison := 0.0
var burn := 0.0
var dashes := 2
var dash_cd := 0.0
var dash_lock := 0.0
var dash_dir := Vector3.ZERO
var air_jumps := 1
var wall_jumps := 2
var coyote := 0.0
var jump_buffer := 0.0
var shot_cd := 0.0
var special_cd := 0.0
var combo := 0
var combo_queued := false
var melee_hit := false
var since_hit := 99.0
var ammo := 3
var reload_t := 0.0
var heat := 0.0 # thermique
var overheat := 0.0
var slide_dir := Vector3.ZERO
var was_on_floor := true
var charge_hit := false
var lunge := false

# Visuel
var model: Node3D
var hips: Node3D
var torso: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var head: Node3D
var lost := {}
var stumps: Array[Node3D] = []
var leak_t := 0.0
var shadow: MeshInstance3D
var mats: Array[ShaderMaterial] = []
var flash := 0.0
var walk_phase := 0.0
var yaw := 0.0
var recoil := 0.0
var look_dir := Vector3.ZERO # forcé (écran de sélection)


func setup(g, mech_id: String, idx: int) -> void:
	game = g
	id = mech_id
	data = MechData.get_data(id)
	player_index = idx
	max_hp = data.hp
	hp = max_hp
	dashes = data.dashes
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.8
	cap.height = 2.8
	cs.shape = cap
	cs.position.y = 1.4
	add_child(cs)
	_rebuild_model()
	shadow = PS1.part(self, "cyl", Vector3(1.0, 0.02, 0), Vector3(0, 0.05, 0), PS1.material(Color(0.02, 0.01, 0.03), "concrete"))
	shadow.top_level = true


func reset_round(pos: Vector3, face: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	hp = max_hp
	dead = false
	state = "move"
	stun_t = 0.0
	invuln = 0.0
	poison = 0.0
	burn = 0.0
	dashes = data.dashes
	dash_lock = 0.0
	ammo = data.mag
	reload_t = 0.0
	heat = 0.0
	overheat = 0.0
	special_cd = 2.0
	shot_cd = 0.0
	combo = 0
	since_hit = 99.0
	yaw = atan2(face.x, face.z)
	_rebuild_model()
	model.rotation = Vector3(0, yaw, 0)


func _rebuild_model() -> void:
	if model:
		model.free()
	mats.clear()
	stumps.clear()
	lost.clear()
	model = Node3D.new()
	add_child(model)
	MechModel.build(self)


# ---------------------------------------------------------------- utilitaires

func hurt_center() -> Vector3:
	return global_position + Vector3.UP * (0.7 if state == "slide" else 1.6)


## Collision projectile / mecha : capsule plus basse pendant la glissade.
func capsule_hit(p: Vector3, r: float) -> bool:
	if dead or invuln > 0.0:
		return false
	var a := global_position + Vector3.UP * (0.5 if state == "slide" else 0.6)
	var b := global_position + Vector3.UP * (0.7 if state == "slide" else 2.3)
	var rad := 0.75 if state == "slide" else 0.95
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (a + ab * t).distance_to(p) < rad + r


func heat_mult() -> float:
	if id == "therm" and heat >= 60.0:
		return 1.3
	return 1.0


func to_target_flat() -> Vector3:
	if not is_instance_valid(target):
		return Vector3(sin(yaw), 0, cos(yaw))
	var d := target.global_position - global_position
	d.y = 0
	if d.length() < 0.05:
		return Vector3(sin(yaw), 0, cos(yaw))
	return d.normalized()


func dist_to_target() -> float:
	return global_position.distance_to(target.global_position) if is_instance_valid(target) else 999.0


func wish_dir() -> Vector3:
	var fwd := to_target_flat()
	var right := fwd.cross(Vector3.UP)
	# la caméra regarde l'ennemi : haut = vers lui, droite = straffe droite
	return (right * input.move.x - fwd * input.move.y).limit_length(1.0)


func can_act() -> bool:
	return not dead and stun_t <= 0.0 and game.fighting


# ---------------------------------------------------------------- dégâts

func take_hit(dmg: float, knock: Vector3, stun: float, from: Mech) -> bool:
	if dead or invuln > 0.0:
		return false
	hp -= dmg
	since_hit = 0.0
	flash = 1.0
	if from and from.data.lifesteal > 0.0 and from.state in ["melee", "slam"]:
		from.hp = minf(from.max_hp, from.hp + dmg * from.data.lifesteal)
	if knock != Vector3.ZERO:
		velocity = knock
	if stun > 0.0:
		stun_t = maxf(stun_t, stun)
		if state in ["melee", "dash", "slide", "charge", "slam"]:
			state = "move"
		combo = 0
	game.on_hit(self, dmg)
	_check_dismember(knock)
	if hp <= 0.0:
		hp = 0.0
		dead = true
		state = "dead"
		velocity = knock * 1.5 + Vector3.UP * 10.0
		_explode_apart(knock)
		game.on_mech_died(self)
	return true


# ---------------------------------------------------------------- démembrement
# Pas de barre de vie : le mecha perd des morceaux au fil des dégâts.
# 70 % : la tête saute. 45 % : le bras de tir. 20 % : le bras de mêlée.
# K.O. : tout part en morceaux.

const LIMBS := [[0.7, "head"], [0.45, "arm_r"], [0.2, "arm_l"]]


func _check_dismember(knock: Vector3) -> void:
	for l in LIMBS:
		if hp / max_hp <= l[0] and not lost.has(l[1]):
			_detach(l[1], knock)


func _detach(part: String, knock: Vector3) -> void:
	if lost.has(part):
		return
	var node: Node3D = get(part)
	if node == null or not is_instance_valid(node) or node.get_parent() == null:
		return
	lost[part] = true
	# Le moignon reste à la place de la pièce et fuit (goo, étincelles, feu).
	var stump := Node3D.new()
	node.get_parent().add_child(stump)
	stump.transform = node.transform
	stumps.append(stump)
	var gt := node.global_transform
	var rb := RigidBody3D.new()
	rb.add_to_group("debris")
	rb.collision_layer = 4
	rb.collision_mask = 1 | 4
	rb.mass = 2.0
	game.world.add_child(rb)
	rb.global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
	node.get_parent().remove_child(node)
	rb.add_child(node)
	node.transform = Transform3D.IDENTITY
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var box := _local_aabb(node)
	bs.size = box.size.max(Vector3(0.3, 0.3, 0.3))
	cs.shape = bs
	cs.position = box.get_center()
	rb.add_child(cs)
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	rb.linear_velocity = velocity * 0.4 + knock * 0.6 + side * randf_range(3, 7) + Vector3.UP * randf_range(7, 12)
	rb.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	set(part, stump)
	var p := gt.origin
	game.fx.burst(p, _leak_color(), 20, 9.0, 0.3, 0.6, id != "bio")
	game.fx.burst(p, Color(1, 0.9, 0.5), 8, 12.0, 0.15, 0.3)
	game.sfx.play("hit_big", p)
	game.shake_at(p, 0.6)


func _explode_apart(knock: Vector3) -> void:
	for part in ["head", "arm_r", "arm_l", "torso", "leg_l", "leg_r"]:
		_detach(part, knock + Vector3(randf_range(-6, 6), randf_range(2, 8), randf_range(-6, 6)))
	knee_l = leg_l
	knee_r = leg_r
	var c := global_position + Vector3.UP * 1.5
	game.fx.explosion(c, 4.0, data.glow)
	game.fx.explosion(c + Vector3.UP, 3.0, Color(1, 0.5, 0.15))
	game.sfx.play("boom", c)


func _leak_color() -> Color:
	match id:
		"bio": return Color(0.45, 0.9, 0.15)
		"elec": return Color(0.4, 0.95, 1.0)
	return Color(1.0, 0.5, 0.1)


func _leak(delta: float) -> void:
	leak_t -= delta
	if leak_t > 0.0 or stumps.is_empty():
		return
	leak_t = 0.06
	for s in stumps:
		if not is_instance_valid(s) or not s.is_inside_tree():
			continue
		var p := s.global_position
		match id:
			"bio":
				game.fx.burst(p, Color(0.45, 0.9, 0.15), 1, 2.0, 0.2, 0.5, false)
			"elec":
				if randf() < 0.5:
					game.fx.burst(p, Color(0.5, 1, 1), 2, 6.0, 0.1, 0.15)
			"therm":
				game.fx.burst(p, Color(1, 0.5, 0.1), 1, 1.5, 0.25, 0.3)
				game.fx.burst(p + Vector3.UP * 0.3, Color(0.25, 0.22, 0.22), 1, 1.0, 0.35, 0.7, false)


static func _local_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in node.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var xf := node.global_transform.affine_inverse() * mi.global_transform
		var b := xf * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


# ---------------------------------------------------------------- boucle

func _physics_process(delta: float) -> void:
	if game == null:
		return
	if game.fighting and not dead:
		input.poll(delta)
	else:
		input.move = Vector2.ZERO
		input.jump_pressed = false
		input.dash_pressed = false
		input.melee_pressed = false
		input.special_pressed = false
		input.shoot_held = false
		input.slide_held = false
		input.slide_pressed = false

	_timers(delta)
	var on_floor := is_on_floor()
	if on_floor:
		coyote = COYOTE
		air_jumps = 1
		wall_jumps = 2
	if input.jump_pressed:
		jump_buffer = BUFFER

	if stun_t > 0.0:
		state = "move" if state != "dead" else state
		_apply_gravity(delta)
		_friction(delta, 10.0 if on_floor else 1.5)
	else:
		match state:
			"move": _st_move(delta, on_floor)
			"dash": _st_dash(delta)
			"slide": _st_slide(delta, on_floor)
			"melee": _st_melee(delta, on_floor)
			"slam": _st_slam(delta, on_floor)
			"charge": _st_charge(delta)
			"dead":
				_apply_gravity(delta)
				_friction(delta, 4.0 if on_floor else 0.5)
	if can_act() and state in ["move", "slide"]:
		_weapons()
	move_and_slide()

	var now_floor := is_on_floor()
	if now_floor and not was_on_floor:
		game.fx.burst(global_position + Vector3.UP * 0.1, Color(0.55, 0.45, 0.4), 6, 4.0, 0.3, 0.35, false)
		game.sfx.play("land", global_position, -6.0)
	was_on_floor = now_floor
	if global_position.y < -25.0:
		global_position = Vector3(0, 6, 0)
		velocity = Vector3.ZERO
		take_hit(max_hp * 0.1, Vector3.ZERO, 0.0, null)


func _timers(delta: float) -> void:
	state_t += delta
	invuln = maxf(0.0, invuln - delta)
	stun_t = maxf(0.0, stun_t - delta)
	shot_cd = maxf(0.0, shot_cd - delta)
	special_cd = maxf(0.0, special_cd - delta)
	dash_lock = maxf(0.0, dash_lock - delta)
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			ammo = data.mag
			if game:
				game.sfx.play("reload", global_position)
	coyote -= delta
	jump_buffer -= delta
	since_hit += delta
	flash = maxf(0.0, flash - delta * 6.0)
	recoil = maxf(0.0, recoil - delta * 4.0)
	if dashes < data.dashes:
		dash_cd += delta
		if dash_cd >= DASH_RECHARGE:
			dash_cd = 0.0
			dashes += 1
	if dead:
		return
	if poison > 0.0:
		poison -= delta
		hp -= 13.0 * delta
	if burn > 0.0:
		burn -= delta
		hp -= 11.0 * delta
		if randf() < 0.3:
			game.fx.burst(global_position + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 2.4), randf_range(-0.6, 0.6)), Color(1, 0.5, 0.1), 1, 2.0, 0.25, 0.3)
	if (poison > 0.0 or burn > 0.0) and hp <= 0.0:
		hp = 1.0 # les dégâts sur la durée ne tuent pas
	match id:
		"bio":
			if since_hit > 3.0 and hp < max_hp:
				hp = minf(max_hp, hp + data.regen * delta)
		"therm":
			if overheat > 0.0:
				overheat -= delta
				heat = maxf(0.0, heat - 45.0 * delta)
				if randf() < 0.5:
					game.fx.burst(global_position + Vector3.UP * 2.6, Color(0.6, 0.6, 0.6), 1, 3.0, 0.4, 0.6, false)
			else:
				heat = maxf(0.0, heat - 13.0 * delta)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		var g := GRAVITY * (1.3 if velocity.y < 0.0 else 1.0)
		velocity.y = maxf(velocity.y - g * delta, -40.0)


func _friction(delta: float, f: float) -> void:
	var h := Vector2(velocity.x, velocity.z)
	h = h.move_toward(Vector2.ZERO, f * delta * 10.0)
	velocity.x = h.x
	velocity.z = h.y


func _set_state(s: String) -> void:
	state = s
	state_t = 0.0


# ---------------------------------------------------------------- états

func _st_move(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var wish := wish_dir() if can_act() else Vector3.ZERO
	var spd: float = data.speed
	var target_v := wish * spd
	var h := Vector3(velocity.x, 0, velocity.z)
	var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
	if h.length() > spd + 0.5:
		# Élan (glissade, dash, saut) : on le perd lentement, surtout en l'air.
		var keep := 22.0 if on_floor else 4.0
		h = h.move_toward(h.normalized() * spd, keep * delta)
		h += wish * AIR_ACCEL * 0.5 * delta
	else:
		h = h.move_toward(target_v, accel * delta)
	velocity.x = h.x
	velocity.z = h.z

	if not can_act():
		return
	# Saut / saut mural / double saut
	if jump_buffer > 0.0:
		if coyote > 0.0:
			_jump(1.0)
		elif is_on_wall_only() and wall_jumps > 0:
			wall_jumps -= 1
			var n := get_wall_normal()
			n.y = 0
			velocity = n.normalized() * 13.0 + wish * 4.0
			velocity.y = data.jump * 1.0
			jump_buffer = 0.0
			game.fx.burst(global_position + Vector3.UP, Color(0.7, 0.7, 0.7), 6, 4.0, 0.25, 0.3, false)
			game.sfx.play("jump", global_position)
		elif air_jumps > 0:
			air_jumps -= 1
			var hv := Vector3(velocity.x, 0, velocity.z)
			if wish.length() > 0.2:
				hv = wish * maxf(hv.length(), spd)
			velocity = Vector3(hv.x, data.jump * 0.92, hv.z)
			jump_buffer = 0.0
			game.fx.ring(global_position, 1.6, data.glow, 0.25)
			game.sfx.play("jump", global_position)
	# Dash
	if input.dash_pressed and dashes > 0 and dash_lock <= 0.0:
		_start_dash(wish)
		return
	# Glissade / plongeon
	if input.slide_pressed:
		if on_floor:
			_start_slide(wish)
			return
		else:
			velocity.y = -34.0 # plongeon : on retombe vite pour glisser à l'atterrissage
	if input.slide_held and on_floor and state_t > 0.05 and Vector3(velocity.x, 0, velocity.z).length() > data.speed * 1.2:
		_start_slide(wish)
		return
	# Corps à corps
	if input.melee_pressed:
		if not on_floor and _height_above_ground() > 2.2:
			_set_state("slam")
			velocity = to_target_flat() * 6.0 + Vector3.DOWN * 46.0
			game.sfx.play("swing", global_position)
		else:
			combo = 0
			_start_melee()
		return
	if input.special_pressed and special_cd <= 0.0 and overheat <= 0.0:
		_special()


func _jump(mult: float) -> void:
	velocity.y = data.jump * mult
	coyote = 0.0
	jump_buffer = 0.0
	game.sfx.play("jump", global_position)


func _height_above_ground() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 50.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - r.position.y if r else 50.0


func _start_dash(wish: Vector3) -> void:
	dashes -= 1
	dash_cd = 0.0
	var side := to_target_flat().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	dash_dir = wish if wish.length() > 0.2 else side
	dash_dir = dash_dir.normalized()
	invuln = 0.13
	_set_state("dash")
	game.fx.burst(global_position + Vector3.UP * 1.2, data.glow, 8, 6.0, 0.25, 0.25)
	game.sfx.play("dash", global_position)


func _st_dash(delta: float) -> void:
	velocity = dash_dir * data.dash_speed
	if randf() < 0.6:
		game.fx.burst(global_position + Vector3.UP * randf_range(0.5, 2.0), data.glow, 1, 0.5, 0.3, 0.2)
	if state_t >= DASH_TIME:
		velocity = dash_dir * data.speed * 1.35
		_set_state("move")
		return
	# Annulations : saut pendant le dash = dash-saut avec élan
	if input.jump_pressed and (is_on_floor() or air_jumps > 0):
		if not is_on_floor():
			air_jumps -= 1
		velocity = dash_dir * data.dash_speed * 0.62
		velocity.y = data.jump * 0.95
		_set_state("move")
		game.sfx.play("jump", global_position)
	elif input.melee_pressed:
		combo = 0
		_start_melee()


func _start_slide(wish: Vector3) -> void:
	var h := Vector3(velocity.x, 0, velocity.z)
	slide_dir = wish if wish.length() > 0.2 else (h.normalized() if h.length() > 1.0 else to_target_flat())
	var spd := maxf(h.length(), data.speed * 1.75)
	velocity = slide_dir * spd
	_set_state("slide")
	game.sfx.play("slide", global_position)


func _st_slide(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var h := Vector3(velocity.x, 0, velocity.z)
	var spd := move_toward(h.length(), data.speed * 0.9, 14.0 * delta)
	var wish := wish_dir()
	slide_dir = slide_dir.slerp(wish, 2.5 * delta).normalized() if wish.length() > 0.2 else slide_dir
	velocity.x = slide_dir.x * spd
	velocity.z = slide_dir.z * spd
	if randf() < 0.7:
		game.fx.burst(global_position + Vector3.UP * 0.15 - slide_dir * 0.6, Color(1, 0.85, 0.5), 1, 3.0, 0.15, 0.2)
	if not can_act():
		_set_state("move")
		return
	if jump_buffer > 0.0 and (on_floor or coyote > 0.0):
		# Saut glissé : garde la vitesse + petit bonus
		velocity.x *= 1.12
		velocity.z *= 1.12
		_jump(0.88)
		_set_state("move")
		return
	if input.dash_pressed and dashes > 0 and dash_lock <= 0.0:
		_start_dash(wish)
		return
	if input.melee_pressed:
		combo = 0
		_start_melee()
		return
	if state_t > SLIDE_TIME and not input.slide_held:
		_set_state("move")
	elif state_t > SLIDE_TIME * 1.8:
		_set_state("move")


func _start_melee() -> void:
	_set_state("melee")
	melee_hit = false
	combo_queued = false
	lunge = dist_to_target() < 11.0
	game.sfx.play("swing", global_position)


func _st_melee(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var d := dist_to_target()
	var rng: float = data.melee_range
	var dur := 0.36 if combo < 2 else 0.5
	if state_t < 0.13 and lunge and d > rng * 0.75:
		var dir := (target.global_position - global_position)
		dir.y = 0
		velocity.x = dir.normalized().x * 26.0
		velocity.z = dir.normalized().z * 26.0
	else:
		_friction(delta, 9.0 if on_floor else 2.0)
	if not melee_hit and state_t >= 0.11:
		melee_hit = true
		_melee_check(d, rng)
	if input.melee_pressed and state_t > 0.08:
		combo_queued = true
	if input.dash_pressed and dashes > 0 and dash_lock <= 0.0 and state_t > 0.12:
		_start_dash(wish_dir())
		return
	if state_t >= dur * (0.62 if combo_queued else 1.0):
		if combo_queued and combo < 2:
			combo += 1
			_start_melee()
		else:
			combo = 0
			_set_state("move")


func _melee_check(d: float, rng: float) -> void:
	if not is_instance_valid(target) or d > rng + 0.8:
		return
	var to := (target.global_position - global_position)
	to.y = 0
	if to.length() > 0.1 and to.normalized().dot(to_target_flat()) < 0.3:
		return
	var dmg: float = data.melee_dmg[combo] * heat_mult()
	var finisher := combo == 2
	var knock := to.normalized() * (17.0 if finisher else 5.0) + Vector3.UP * (9.0 if finisher else 2.0)
	var stun := 0.55 if finisher else 0.32
	if id == "therm" and finisher:
		knock *= 1.35
	if id == "elec" and finisher:
		stun = 0.85
	var hit_pos := target.hurt_center()
	if target.take_hit(dmg, knock, stun, self):
		game.hitstop(0.11 if finisher else 0.055)
		game.shake_at(hit_pos, 0.6 if finisher else 0.3)
		game.fx.burst(hit_pos, data.glow, 14 if finisher else 8, 9.0, 0.3, 0.35)
		game.fx.burst(hit_pos, Color(1, 1, 0.8), 6, 12.0, 0.15, 0.2)
		if id == "elec":
			game.fx.arc(global_position + Vector3.UP * 1.6, hit_pos, data.glow)
		game.sfx.play("hit_big" if finisher else "hit", hit_pos)
		if id == "therm":
			heat = minf(100.0, heat + 6.0)


func _st_slam(delta: float, on_floor: bool) -> void:
	if not on_floor:
		velocity.y = -46.0
		if state_t > 1.5:
			_set_state("move")
		return
	if state_t < 10.0:
		# Impact
		state_t = 10.0
		velocity = Vector3.ZERO
		var r := 4.8
		game.fx.ring(global_position + Vector3.UP * 0.2, r, data.glow, 0.3)
		game.fx.burst(global_position, Color(0.6, 0.5, 0.45), 16, 9.0, 0.4, 0.5, false)
		game.shake_at(global_position, 0.7)
		game.sfx.play("hit_big", global_position)
		if is_instance_valid(target) and target.global_position.distance_to(global_position) < r and target.global_position.y - global_position.y < 2.5:
			var push := target.global_position - global_position
			push.y = 0
			if target.take_hit(70.0 * heat_mult(), push.normalized() * 10.0 + Vector3.UP * 13.0, 0.5, self):
				game.hitstop(0.08)
	_friction(delta, 20.0)
	if state_t > 10.25:
		_set_state("move")


func _st_charge(delta: float) -> void:
	var dir := to_target_flat()
	var h := Vector3(velocity.x, 0, velocity.z).normalized()
	h = h.slerp(dir, 3.0 * delta).normalized()
	velocity = h * 44.0
	velocity.y = 0.0
	game.fx.burst(global_position + Vector3.UP * 1.8 - h * 1.2, Color(1, 0.55, 0.15), 2, 3.0, 0.45, 0.3)
	if not charge_hit and dist_to_target() < 3.2:
		charge_hit = true
		var hp_pos := target.hurt_center()
		if target.take_hit(135.0 * heat_mult(), h * 24.0 + Vector3.UP * 9.0, 0.65, self):
			game.hitstop(0.12)
			game.shake_at(hp_pos, 0.9)
			game.fx.explosion(hp_pos, 2.5, data.glow)
			game.sfx.play("boom", hp_pos)
		velocity = -h * 6.0
		_set_state("move")
		return
	if state_t > 0.55 or is_on_wall():
		velocity = h * data.speed
		_set_state("move")


# ---------------------------------------------------------------- armes

func _weapons() -> void:
	if not input.shoot_held or shot_cd > 0.0 or reload_t > 0.0 or not is_instance_valid(target):
		return
	if id == "therm" and overheat > 0.0:
		return
	var muzzle := global_position + Vector3.UP * 1.9 + Vector3(sin(yaw), 0, cos(yaw)) * 1.1 + Vector3(cos(yaw), 0, -sin(yaw)) * -0.9
	var aim := target.hurt_center()
	match id:
		"bio":
			var flat := aim - muzzle
			var dy := flat.y
			flat.y = 0
			var hs := 34.0
			var t := maxf(flat.length() / hs, 0.12)
			var v := flat.normalized() * hs
			v.y = (dy + 0.5 * 16.0 * t * t) / t
			_spawn("acid", muzzle, v)
			game.sfx.play("acid", muzzle)
		"elec":
			var dir := (aim - muzzle).normalized()
			_spawn("bolt", muzzle, dir * 115.0)
			game.sfx.play("rail", muzzle)
			game.fx.arc(muzzle, muzzle + dir * 4.0, data.glow)
		"therm":
			var dir := (aim - muzzle).normalized()
			dir = (dir + Vector3.UP * 0.12).normalized()
			_spawn("rocket", muzzle, dir * 38.0)
			game.sfx.play("rocket", muzzle)
			_add_heat(22.0)
	shot_cd = data.shot_cd
	recoil = 1.0
	# Recul : le mecha est repoussé, la caméra encaisse, gros flash au canon.
	var back := -to_target_flat()
	var kick: float = data.recoil
	velocity += back * kick
	if not is_on_floor():
		velocity.y += kick * 0.35
	game.fx.flash(muzzle, data.glow, 0.9 + kick * 0.05)
	game.fx.burst(muzzle, Color(0.35, 0.3, 0.3), 5, 3.0, 0.35, 0.5, false)
	game.kick(self, kick / 11.0)
	ammo -= 1
	if ammo <= 0:
		reload_t = data.reload
		game.sfx.play("clack", global_position)


func _add_heat(v: float) -> void:
	heat += v
	if heat >= 100.0:
		heat = 100.0
		overheat = 2.4
		game.sfx.play("overheat", global_position)
		game.fx.burst(global_position + Vector3.UP * 2.4, Color(1, 0.4, 0.1), 16, 7.0, 0.3, 0.5)


func _spawn(kind: String, pos: Vector3, v: Vector3) -> void:
	game.spawn_projectile(self, kind, pos, v)


func _special() -> void:
	special_cd = data.special_cd
	match id:
		"bio":
			var from := global_position + Vector3.UP * 1.8
			var dir := (target.hurt_center() - from).normalized()
			_spawn("hook", from, dir * 55.0)
			game.sfx.play("hook", from)
		"elec":
			var c := global_position + Vector3.UP * 1.2
			game.fx.ring(c, 10.0, data.glow, 0.4)
			game.fx.ring(c + Vector3.UP * 0.8, 8.0, Color(1, 1, 1), 0.3)
			game.sfx.play("emp", c)
			invuln = 0.25
			if dist_to_target() < 10.0:
				game.fx.arc(c, target.hurt_center(), data.glow)
				game.fx.arc(c, target.hurt_center(), Color(1, 1, 1))
				if target.take_hit(65.0, Vector3.UP * 4.0, 1.1, self):
					target.dash_lock = 2.5
					game.hitstop(0.08)
		"therm":
			charge_hit = false
			velocity = to_target_flat() * 44.0
			_set_state("charge")
			_add_heat(25.0)
			game.sfx.play("charge", global_position)
			game.shake_at(global_position, 0.3)


# ---------------------------------------------------------------- animation

func _process(delta: float) -> void:
	if model == null:
		return
	if game and not dead:
		_leak(delta)
	# Orientation vers l'ennemi (verrouillage)
	var want := atan2(to_target_flat().x, to_target_flat().z)
	if look_dir != Vector3.ZERO:
		want = atan2(look_dir.x, look_dir.z)
	if state == "dash" or state == "charge":
		var v := Vector3(velocity.x, 0, velocity.z)
		if state == "charge" and v.length() > 1.0:
			want = atan2(v.x, v.z)
	yaw = lerp_angle(yaw, want, clampf(14.0 * delta, 0.0, 1.0))
	var h := Vector3(velocity.x, 0, velocity.z)
	var local := h.rotated(Vector3.UP, -yaw)
	var spd := h.length()
	var lean_x := clampf(local.z * 0.012, -0.35, 0.35)
	var lean_z := clampf(-local.x * 0.012, -0.35, 0.35)
	var on_floor := is_on_floor()
	walk_phase += delta * spd * 0.55 * (1.0 if local.z >= 0.0 else -1.0)
	var swing := sin(walk_phase) * clampf(spd / 8.0, 0.0, 1.0) * 0.75
	var body_y := 0.0
	var leg_a_l := swing
	var leg_a_r := -swing
	var knee_l_a := maxf(0.0, -sin(walk_phase)) * 0.8 * clampf(spd / 8.0, 0.0, 1.0)
	var knee_r_a := maxf(0.0, sin(walk_phase)) * 0.8 * clampf(spd / 8.0, 0.0, 1.0)
	var arm_l_x := -0.2 + swing * 0.3
	var arm_r_x := -1.45 - recoil * 0.9
	if reload_t > 0.0:
		arm_r_x = -0.4 + sin(reload_t * 9.0) * 0.25
	var torso_y := 0.0
	var roll := 0.0
	body_y = absf(sin(walk_phase)) * 0.12 * clampf(spd / 8.0, 0.0, 1.0)
	if not on_floor:
		leg_a_l = 0.5
		leg_a_r = -0.2
		knee_l_a = 1.1
		knee_r_a = 0.6
		body_y = 0.0
	match state:
		"slide":
			body_y = -0.85
			lean_x = -0.5
			leg_a_l = 1.4
			leg_a_r = 1.1
			knee_l_a = 0.2
			knee_r_a = 1.2
			arm_l_x = 0.6
		"dash":
			lean_x = 0.4 * signf(local.z)
			roll = -local.x * 0.02
			arm_l_x = 0.8
		"melee":
			var t := clampf(state_t / 0.22, 0.0, 1.0)
			torso_y = lerpf(-1.2, 1.0, t) * (1.0 if combo != 1 else -1.0)
			arm_l_x = lerpf(-2.6, -0.6, t) if combo != 2 else lerpf(-3.0, 0.4, t)
			lean_x = 0.25
		"slam":
			arm_l_x = -2.8
			lean_x = 0.5
			knee_l_a = 1.4
			knee_r_a = 1.4
		"charge":
			lean_x = 0.7
			arm_l_x = -1.6
			arm_r_x = -1.6
		"dead":
			lean_x = -1.2
			body_y = -1.0
			roll = 0.4
	if stun_t > 0.0 and not dead:
		roll = sin(Time.get_ticks_msec() * 0.03) * 0.2
		lean_x = -0.3
	var k := clampf(18.0 * delta, 0.0, 1.0)
	model.rotation.y = yaw
	model.rotation.x = lerpf(model.rotation.x, lean_x, k)
	model.rotation.z = lerpf(model.rotation.z, lean_z + roll, k)
	hips.position.y = lerpf(hips.position.y, 1.5 + body_y, k)
	torso.rotation.y = lerpf(torso.rotation.y, torso_y, k)
	leg_l.position.y = hips.position.y
	leg_r.position.y = hips.position.y
	leg_l.rotation.x = lerpf(leg_l.rotation.x, -leg_a_l, k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -leg_a_r, k)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, knee_l_a, k)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, knee_r_a, k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_l_x, k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_r_x, k)
	# Clignotement : blanc quand touché, invisible-ish pendant l'invulnérabilité
	var fc := Color(1, 1, 1, flash * 0.9)
	if overheat > 0.0 and flash <= 0.0:
		fc = Color(1, 0.3, 0.05, 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.02))
	elif stun_t > 0.0 and flash <= 0.0:
		fc = Color(0.4, 0.9, 1, 0.3) if (target and target.id == "elec") else Color(1, 1, 0.6, 0.2)
	elif invuln > 0.0:
		fc = Color(data.glow, 0.5)
	elif poison > 0.0:
		fc = Color(0.4, 1, 0.2, 0.2)
	for m in mats:
		m.set_shader_parameter("flash_color", fc)
	# Ombre « blob » collée au sol
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 40.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r:
		shadow.visible = true
		shadow.global_position = r.position + Vector3.UP * 0.04
		var s := clampf(1.0 - (global_position.y - r.position.y) / 14.0, 0.3, 1.0)
		shadow.scale = Vector3(s, 1, s)
	else:
		shadow.visible = false
