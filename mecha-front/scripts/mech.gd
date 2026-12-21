class_name Mech
extends Node3D
## Le mecha n'utilise pas le moteur physique de Godot : ses collisions sont
## calculées ici (capsule contre boîtes du décor), pour qu'un combat se rejoue
## à l'identique à partir des seules commandes (base du jeu en ligne).
## Un mecha : déplacements nerveux (dash, double saut, saut mural, glissade,
## plongeon), corps à corps en combo, tir de classe, spéciale de famille,
## et dégâts localisés : chaque pièce peut être arrachée, avec ses
## conséquences, mais le combat continue jusqu'au bout.

const GRAVITY := 36.0
const GROUND_ACCEL := 62.0 # divisé par la masse : les mechas lourds ont de l'inertie
const AIR_ACCEL := 26.0
const DASH_TIME := 0.17
const SLIDE_TIME := 0.7
const COYOTE := 0.1
const BUFFER := 0.13
const PART_DMG := 1.5 # les pièces cassent avant que le mecha ne meure

var game
var id := "" # famille : bio, elec, therm
var cls := "" # classe : assault, vanguard, sniper, heavy, recon, artillery
var data: Dictionary
var player_index := 0
# Collisions maison
const RADIUS := 0.8
const BODY_H := 2.8
var velocity := Vector3.ZERO
var on_floor_now := false
var on_wall_now := false
var wall_normal := Vector3.ZERO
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
# Jauge d'énergie unique (EN) : dash, propulseurs, parade, spéciale
var en := 100.0
var en_delay := 0.0
var en_lock := 0.0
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
var melee_kind := "normal" # normal, kick, stab
var since_hit := 99.0
var ammo := 3
var reload_t := 0.0
var heat := 0.0 # thermique
var overheat := 0.0
var jam_t := 0.0 # brouillage subi
var frenzy_t := 0.0 # bio : sacrifice
var flame_t := 0.0 # thermique : lance-flammes
var flame_tick := 0.0
var blocking := false
var slide_dir := Vector3.ZERO
var was_on_floor := true
# Parade
const PARRY_TIME := 0.42
const PARRY_PERFECT := 0.16
var parry_cd := 0.0
var parried := false
var riposte_t := 0.0
# Visée libre
var aim_yaw := 0.0
var aim_pitch := 0.0
var ai_turn := 4.0
var locked := false # verrouillage manuel sur l'adversaire
# Poids
var mass := 1.0
var boosting := false
var fall_speed := 0.0
var squash := 0.0
var step_phase := 0.0
var lunge := false

# Pièces
var part_hp := {}
var lost := {}
var stumps: Array[Node3D] = []
var leak_t := 0.0
var arm_blade := false # bio : bras-lame repoussé sur le moignon gauche
var muzzle_len := 1.3

# Visuel
var model: Node3D
var hips: Node3D
var torso: Node3D
var chest: Node3D
var reactor: Node3D
var head: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var shadow: MeshInstance3D
var mats: Array[ShaderMaterial] = []
var flash := 0.0
var walk_phase := 0.0
var hit_jerk := 0.0
# Anti-enchaînement : on ne peut pas se faire enfermer dans un combo
var chain_hits := 0
var chain_t := 0.0
var stun_immune := 0.0
var hard_stun := false
var melee_cd := 0.0
var hit_side := 0.0
var yaw := 0.0
var recoil := 0.0
var look_dir := Vector3.ZERO # forcé (écran de sélection)


func setup(g, fam: String, klass: String, idx: int) -> void:
	game = g
	id = fam
	cls = klass
	data = MechData.make(fam, klass)
	mass = data.mass
	player_index = idx
	max_hp = data.hp
	hp = max_hp
	en = MechData.ENERGY.max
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
	parry_cd = 0.0
	riposte_t = 0.0
	invuln = 0.0
	poison = 0.0
	burn = 0.0
	en = MechData.ENERGY.max
	dash_lock = 0.0
	ammo = data.mag
	reload_t = 0.0
	heat = 0.0
	overheat = 0.0
	en_delay = 0.0
	en_lock = 0.0
	jam_t = 0.0
	frenzy_t = 0.0
	flame_t = 0.0
	special_cd = 2.0
	shot_cd = 0.0
	combo = 0
	since_hit = 99.0
	arm_blade = false
	yaw = atan2(face.x, face.z)
	aim_yaw = yaw
	aim_pitch = 0.0
	locked = false
	squash = 0.0
	_rebuild_model()
	model.rotation = Vector3(0, yaw, 0)


func _rebuild_model() -> void:
	if model:
		model.free()
	mats.clear()
	stumps.clear()
	lost.clear()
	part_hp.clear()
	for p in MechData.PARTS:
		part_hp[p] = max_hp * MechData.PARTS[p][0]
	model = Node3D.new()
	add_child(model)
	MechModel.build(self)


# ---------------------------------------------------------------- état des pièces

func legs_lost() -> int:
	return int(lost.has("leg_l")) + int(lost.has("leg_r"))


func legless() -> bool:
	return legs_lost() >= 2


func radar_down() -> bool:
	return lost.has("head") or jam_t > 0.0


func power_mult() -> float:
	var m := 1.0
	if id == "therm" and heat >= 60.0:
		m *= 1.3
	if lost.has("reactor"):
		m *= 0.8
	if legless():
		m *= 1.3 # immobilisé, mais toujours dangereux
	return m


func speed_mult() -> float:
	var m := 1.0
	match legs_lost():
		1: m = 0.62
		2: m = 0.28
	if frenzy_t > 0.0:
		m *= 1.2
	if blocking:
		m *= 0.5
	if flame_t > 0.0:
		m *= 0.7
	return m


func armor() -> float:
	return data.armor - (0.35 if lost.has("torso") else 0.0)


## Dépense d'énergie. Possible tant que la jauge n'est pas vide ; la vider
## bloque toute dépense (donc toute esquive) pendant un moment.
func spend(cost: float) -> bool:
	if en_lock > 0.0 or en <= 0.0:
		if game:
			game.sfx.play("clack", global_position, -6.0)
		return false
	en -= cost
	en_delay = MechData.ENERGY.regen_delay
	if en <= 0.0:
		en = 0.0
		en_lock = MechData.ENERGY.empty_lock
		if game:
			game.sfx.play("overheat", global_position, -4.0)
	return true


func _regen_en(delta: float) -> void:
	var E: Dictionary = MechData.ENERGY
	if en_lock > 0.0:
		en_lock -= delta
		return
	if en_delay > 0.0:
		en_delay -= delta
		return
	var r: float = (E.regen_ground if is_on_floor() else E.regen_air) * data.en_regen
	if lost.has("reactor"):
		r *= E.reactor_lost_mult
	en = minf(E.max, en + r * delta)


func dash_cost() -> float:
	return MechData.ENERGY.dash * data.dash_cost


func can_dash() -> bool:
	return dash_lock <= 0.0 and en_lock <= 0.0 and en > 0.0


# ---------------------------------------------------------------- utilitaires

func hurt_center() -> Vector3:
	if legless():
		return global_position + Vector3.UP * 0.8
	return global_position + Vector3.UP * (0.7 if state == "slide" else 1.6)


## Collision projectile / mecha : capsule plus basse en glissade ou sans jambes.
func capsule_hit(p: Vector3, r: float) -> bool:
	if dead or invuln > 0.0:
		return false
	var low := state == "slide" or legless()
	var a := global_position + Vector3.UP * (0.5 if low else 0.6)
	var b := global_position + Vector3.UP * (1.1 if low else 2.3)
	var rad := 0.8 if low else 0.95
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (a + ab * t).distance_to(p) < rad + r


func facing() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


func to_target_flat() -> Vector3:
	if not is_instance_valid(target):
		return facing()
	var d := target.global_position - global_position
	d.y = 0
	if d.length() < 0.05:
		return facing()
	return d.normalized()


func dist_to_target() -> float:
	return global_position.distance_to(target.global_position) if is_instance_valid(target) else 999.0


func aim_flat() -> Vector3:
	return Vector3(sin(aim_yaw), 0, cos(aim_yaw))


func aim_dir() -> Vector3:
	return Vector3(sin(aim_yaw) * cos(aim_pitch), sin(aim_pitch), cos(aim_yaw) * cos(aim_pitch))


## Origine de la caméra (même formule que dans main.gd).
func cam_origin() -> Vector3:
	var right := aim_flat().cross(Vector3.UP)
	var anchor := global_position + Vector3.UP * (1.3 if legless() else 2.4)
	return anchor - aim_dir() * 7.0 + Vector3.UP * 1.2 + right * 1.3


## Point visé au centre de l'écran : décor ou ennemi le long du rayon caméra.
func aim_point() -> Vector3:
	if input and input.aim_at != Vector3.INF:
		return input.aim_at
	if locked and is_instance_valid(target) and not target.dead and not radar_down():
		# verrouillé : on vise le point du corps sous le viseur, sinon le centre
		var o0 := cam_origin()
		var d0 := aim_dir()
		var c0 := target.hurt_center()
		var cl := o0 + d0 * maxf(0.0, (c0 - o0).dot(d0))
		return cl if cl.distance_to(c0) < 1.6 else c0
	var o := cam_origin()
	var d := aim_dir()
	var far := o + d * 200.0
	var q := PhysicsRayQueryParameters3D.create(o, far, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = r.position if r else far
	if is_instance_valid(target) and not target.dead:
		# l'ennemi est-il sur la ligne de visée ? (avant le décor)
		var c := target.hurt_center()
		var t := (c - o).dot(d)
		if t > 0.0 and t < o.distance_to(end):
			var closest := o + d * t
			if closest.distance_to(c) < 1.3:
				return closest
	# on ignore ce qui est entre la caméra et le mecha lui-même
	if o.distance_to(end) < 7.5:
		return o + d * 60.0
	return end


func aim_on_target() -> bool:
	if not is_instance_valid(target) or target.dead:
		return false
	return aim_point().distance_to(target.hurt_center()) < 1.4


func _update_aim(delta: float) -> void:
	if input.lock_pressed:
		if locked:
			locked = false
		elif is_instance_valid(target) and not target.dead and dist_to_target() < 80.0:
			locked = true
		game.sfx.play("menu", global_position, -4.0)
	if locked and (not is_instance_valid(target) or target.dead or dist_to_target() > 90.0):
		locked = false
	if locked:
		# Verrouillé : la visée suit l'adversaire (instable si le radar est HS)
		var to := target.hurt_center() - cam_origin()
		var want_yaw := atan2(to.x, to.z)
		var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
		var rate := 14.0
		if radar_down():
			rate = 3.0
			want_yaw += sin(game.tick * 0.07) * 0.12
		aim_yaw = lerp_angle(aim_yaw, want_yaw, clampf(rate * delta, 0.0, 1.0))
		aim_pitch = lerpf(aim_pitch, want_pitch, clampf(rate * delta, 0.0, 1.0))
		# un peu de souris reste possible pour viser une pièce
		aim_yaw -= input.look.x * 0.3
		aim_pitch -= input.look.y * 0.3
	elif input.aim_at != Vector3.INF:
		# IA : tourne vers le point visé avec une vitesse limitée
		var to := input.aim_at - (global_position + Vector3.UP * 2.0)
		var want_yaw := atan2(to.x, to.z)
		var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
		var dy := wrapf(want_yaw - aim_yaw, -PI, PI)
		aim_yaw += clampf(dy, -ai_turn * delta, ai_turn * delta)
		aim_pitch = move_toward(aim_pitch, want_pitch, ai_turn * delta)
	else:
		var turn := 1.0 if not radar_down() else 0.7
		aim_yaw -= input.look.x * turn
		aim_pitch -= input.look.y * turn
	aim_pitch = clampf(aim_pitch, -0.7, 0.9)


func wish_dir() -> Vector3:
	var fwd := aim_flat()
	var right := fwd.cross(Vector3.UP)
	# la caméra regarde l'ennemi : haut = vers lui, droite = straffe droite
	return (right * input.move.x - fwd * input.move.y).limit_length(1.0)


# ---------------------------------------------------------------- collisions maison

func is_on_floor() -> bool:
	return on_floor_now


func is_on_wall() -> bool:
	return on_wall_now


func is_on_wall_only() -> bool:
	return on_wall_now and not on_floor_now


## Déplace le mecha de velocity * delta en glissant sur le décor.
func _kin_move(delta: float) -> void:
	var was_floor := on_floor_now
	on_floor_now = false
	on_wall_now = false
	var motion := velocity * delta
	var n := maxi(1, ceili(motion.length() / 0.35))
	for i in n:
		global_position += motion / n
		_resolve()
	# Accroche au sol (descente de rampes) si l'on n'a pas sauté
	if was_floor and not on_floor_now and velocity.y <= 0.0:
		var keep := global_position
		global_position.y -= 0.45
		_resolve()
		if not on_floor_now:
			global_position = keep
	if on_floor_now and velocity.y < 0.0:
		velocity.y = 0.0
	_push_other()


func _resolve() -> void:
	if game == null or game.arena == null:
		return
	for it in 4:
		var moved := false
		for b in game.arena.boxes:
			var tr: Transform3D = b[0]
			if global_position.distance_to(tr.origin) > b[2] + BODY_H + 1.0:
				continue
			var he: Vector3 = b[1]
			var inv := tr.affine_inverse()
			var a := inv * (global_position + Vector3.UP * RADIUS)
			var c := inv * (global_position + Vector3.UP * (BODY_H - RADIUS))
			# point de la capsule le plus proche de la boîte (quelques itérations)
			var p := (a + c) * 0.5
			var q := p.clamp(-he, he)
			for k in 3:
				var ab := c - a
				var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				p = a + ab * t
				q = p.clamp(-he, he)
			var d := p - q
			var dist := d.length()
			if dist >= RADIUS:
				continue
			var nl: Vector3
			var depth: float
			if dist > 0.0001:
				nl = d / dist
				depth = RADIUS - dist
			else:
				# centre dans la boîte : sortie par l'axe le moins enfoncé
				var pen := he - p.abs()
				if pen.x <= pen.y and pen.x <= pen.z:
					nl = Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0)
					depth = pen.x + RADIUS
				elif pen.y <= pen.z:
					nl = Vector3(0, signf(p.y) if p.y != 0.0 else 1.0, 0)
					depth = pen.y + RADIUS
				else:
					nl = Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)
					depth = pen.z + RADIUS
			var nw := (tr.basis * nl).normalized()
			moved = true
			if nw.y > 0.6:
				# sol (ou rampe) : on remonte à la verticale, sans glisser
				on_floor_now = true
				global_position.y += depth / nw.y
				velocity.y = maxf(velocity.y, 0.0)
			elif nw.y < -0.6:
				global_position += nw * depth
				velocity.y = minf(velocity.y, 0.0)
			else:
				var nh := Vector3(nw.x, 0, nw.z).normalized()
				on_wall_now = true
				wall_normal = nh
				global_position += nh * (depth / maxf(Vector3(nw.x, 0, nw.z).length(), 0.3))
				var vn := velocity.dot(nh)
				if vn < 0.0:
					velocity -= nh * vn
		if not moved:
			break


## Les deux mechas ne se traversent pas.
func _push_other() -> void:
	if not is_instance_valid(target) or target.dead or dead:
		return
	var d := global_position - target.global_position
	if absf(d.y) > BODY_H:
		return
	d.y = 0.0
	var dist := d.length()
	var minl := RADIUS * 2.0
	if dist >= minl:
		return
	var nrm := d / dist if dist > 0.0001 else Vector3(1, 0, 0)
	var over := minl - dist
	global_position += nrm * over * 0.5
	target.global_position -= nrm * over * 0.5


func can_act() -> bool:
	return not dead and stun_t <= 0.0 and game.fighting


## Bout du canon, calculé depuis l'état de simulation seul (jamais depuis le
## modèle animé, qui dépend de l'affichage).
func muzzle() -> Vector3:
	var base := global_position + Vector3.UP * ((1.3 if legless() else 2.3) - 0.0)
	if lost.has("arm_r"):
		return base + facing() * 1.0
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	return base + right * 0.95 + aim_dir() * muzzle_len


# ---------------------------------------------------------------- dégâts

## 0 = pas de parade, 1 = parade parfaite, 2 = garde (coup encaissé en partie).
func parry_state(from: Mech) -> int:
	if state != "parry" or not from:
		return 0
	var to_from := from.global_position - global_position
	to_from.y = 0
	if to_from.length() > 0.1 and to_from.normalized().dot(facing()) < -0.1:
		return 0 # dans le dos : pas de parade
	if state_t <= PARRY_PERFECT:
		return 1
	if state_t <= PARRY_TIME - 0.1:
		return 2
	return 0


## Parade parfaite : l'attaquant au corps à corps est sonné, longtemps.
func perfect_parry(from: Mech, at: Vector3) -> void:
	parried = true
	riposte_t = 1.6
	invuln = maxf(invuln, 0.2)
	en = minf(MechData.ENERGY.max, en + 25.0)
	en_lock = 0.0
	parry_cd = 0.0
	game.hitstop(0.16)
	game.shake_at(at, 0.5)
	game.fx.flash(at, Color(1, 1, 1), 3.5)
	game.fx.ring(at, 3.0, Color(0.9, 0.95, 1.0), 0.25)
	game.fx.burst(at, Color(1, 1, 0.85), 18, 14.0, 0.25, 0.25)
	game.sfx.play("parry", at)
	game.parry_event(self, from)
	if from and from.state in ["melee", "slam"]:
		from.staggered(self)


func staggered(by: Mech) -> void:
	var away := global_position - by.global_position
	away.y = 0
	velocity = away.normalized() * 9.0 + Vector3.UP * 3.0
	stun_t = maxf(stun_t, 1.3)
	hard_stun = true # sonné par une parade : impossible de s'en dégager
	state = "move"
	combo = 0
	flash = 1.0
	game.sfx.play("stagger", global_position)


func take_hit(dmg: float, knock: Vector3, stun: float, from: Mech, at := Vector3.INF, dir := Vector3.ZERO) -> bool:
	if dead or invuln > 0.0:
		return false
	match parry_state(from):
		1:
			perfect_parry(from, hurt_center() + facing() * 0.8)
			return false
		2:
			dmg *= 0.5
			knock *= 0.3
			stun = 0.0
			game.fx.burst(hurt_center() + facing() * 0.8, Color(0.9, 0.9, 1.0), 6, 7.0, 0.15, 0.2)
			game.sfx.play("guard", global_position)
	# Parade au bouclier (Vanguard) : seulement de face
	if blocking and from and not lost.has("arm_r"):
		var to_from := from.global_position - global_position
		to_from.y = 0
		if to_from.normalized().dot(facing()) > 0.2:
			dmg *= 0.2
			knock *= 0.25
			stun = 0.0
			part_hp["arm_r"] -= dmg * 2.5
			game.fx.burst(muzzle(), Color(1, 0.9, 0.6), 8, 9.0, 0.15, 0.2)
			game.sfx.play("land", global_position)
			at = muzzle()
	dmg *= 1.0 - armor()
	hp -= dmg
	since_hit = 0.0
	flash = 1.0
	# À-coup du châssis : plus le coup est gros, plus le mecha encaisse
	hit_jerk = maxf(hit_jerk, clampf(dmg / 50.0, 0.35, 1.0))
	if dir != Vector3.ZERO:
		hit_side = clampf(dir.rotated(Vector3.UP, -yaw).x, -1.0, 1.0)
	var part := _pick_part(at, dir)
	if not blocking or part == "arm_r":
		part_hp[part] -= dmg * PART_DMG
	if from and from.state in ["melee", "slam"]:
		var ls: float = from.data.lifesteal + (0.3 if from.frenzy_t > 0.0 else 0.0)
		if ls > 0.0:
			from.hp = minf(from.max_hp, from.hp + dmg * ls)
	if legless():
		knock *= 0.3
	# Coups de mêlée reçus à la suite : l'étourdissement diminue, puis au 3e
	# coup le mecha encaisse sans être sonné (« armure ») et est repoussé.
	if from and from.state in ["melee", "slam"]:
		chain_hits = chain_hits + 1 if chain_t > 0.0 else 1
		chain_t = 1.1
		stun *= pow(0.55, chain_hits - 1)
		if chain_hits >= 3:
			stun = 0.0
			knock *= 1.6
			stun_immune = 0.9
			chain_hits = 0
			game.fx.ring(hurt_center(), 2.5, Color(1, 1, 1), 0.2)
	if stun_immune > 0.0:
		stun = 0.0
	if knock != Vector3.ZERO:
		velocity = knock
	if stun > 0.0:
		hard_stun = false
		stun_t = maxf(stun_t, stun)
		if state in ["melee", "dash", "slide", "slam"]:
			state = "move"
		combo = 0
	game.on_hit(self, dmg)
	if part_hp[part] <= 0.0 and not lost.has(part) and hp > 0.0:
		_break(part, knock)
	if hp <= 0.0:
		hp = 0.0
		dead = true
		state = "dead"
		velocity = knock * 1.5 + Vector3.UP * 10.0
		_explode_apart(knock)
		game.on_mech_died(self)
	return true


func _pick_part(at: Vector3, dir: Vector3) -> String:
	var p := ""
	if at == Vector3.INF:
		var alive := []
		for k in MechData.PARTS:
			if not lost.has(k):
				alive.append(k)
		p = alive[game.rng.randi() % alive.size()] if alive.size() > 0 else "torso"
	else:
		var local := (at - global_position).rotated(Vector3.UP, -yaw)
		var h := local.y + (1.1 if legless() else 0.0)
		var from_back := dir != Vector3.ZERO and Vector3(dir.x, 0, dir.z).normalized().dot(facing()) > 0.35
		if h > 2.45:
			p = "head"
		elif h < 1.25:
			p = "leg_l" if local.x < 0.0 else "leg_r"
		elif absf(local.x) > 0.6:
			p = "arm_l" if local.x < 0.0 else "arm_r"
		else:
			p = "reactor" if from_back else "torso"
	if lost.has(p):
		for alt in ["torso", "reactor", "head", "arm_l", "arm_r", "leg_l", "leg_r"]:
			if not lost.has(alt):
				return alt
	return p


## Point d'impact au hasard sur le corps (corps à corps).
func random_hit_point(high := false) -> Vector3:
	var local := Vector3(game.rng.randf_range(-1.0, 1.0), game.rng.randf_range(1.5 if high else 0.6, 2.8), 0.3)
	if legless():
		local.y -= 1.1
	return global_position + local.rotated(Vector3.UP, yaw)


func apply_effect(t: Mech, strength: float) -> void:
	if not is_instance_valid(t) or t.dead or game.rng.randf() > strength:
		return
	match id:
		"bio": t.poison = maxf(t.poison, 2.5)
		"elec":
			t.dash_lock = maxf(t.dash_lock, 0.8)
			t.jam_t = maxf(t.jam_t, 0.5)
		"therm": t.burn = maxf(t.burn, 2.0)


# ---------------------------------------------------------------- démembrement

func _break(part: String, knock: Vector3) -> void:
	var node_name := part
	if part == "torso":
		node_name = "chest"
	_detach(part, node_name, knock)
	game.part_event(self, part)
	match part:
		"arm_r":
			blocking = false
			# Lame secondaire qui jaillit du moignon
			var st := _stump_of("arm_r")
			if st:
				MechModel.blade(st, self, id == "bio")
		"reactor":
			pass # la recharge d'énergie est divisée par deux (voir _regen_en)
		"leg_l", "leg_r":
			if legless():
				game.part_event(self, "legless")


func _stump_of(part: String) -> Node3D:
	var n = get(part)
	return n if n is Node3D else null


func _detach(part: String, node_name: String, knock: Vector3) -> void:
	if lost.has(part):
		return
	var node: Node3D = get(node_name)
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
	set(node_name, stump)
	if part == "leg_l":
		knee_l = stump
	elif part == "leg_r":
		knee_r = stump
	var p := gt.origin
	game.fx.burst(p, _leak_color(), 20, 9.0, 0.3, 0.6, id != "bio")
	game.fx.burst(p, Color(1, 0.9, 0.5), 8, 12.0, 0.15, 0.3)
	game.sfx.play("hit_big", p)
	game.shake_at(p, 0.6)


func _explode_apart(knock: Vector3) -> void:
	for part in ["head", "arm_r", "arm_l", "reactor", "leg_l", "leg_r"]:
		_detach(part, part, knock + Vector3(randf_range(-6, 6), randf_range(2, 8), randf_range(-6, 6)))
	_detach("core", "torso", knock)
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
	leak_t = 0.07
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
	if game == null or game.frozen():
		return
	if game.fighting and not dead:
		input.poll(delta)
		if game.recording:
			game.record_input(player_index, input)
		_update_aim(delta)
	else:
		input.move = Vector2.ZERO
		input.jump_pressed = false
		input.dash_pressed = false
		input.melee_pressed = false
		input.special_pressed = false
		input.parry_pressed = false
		input.lock_pressed = false
		input.shoot_held = false
		input.slide_held = false
		input.slide_pressed = false

	_timers(delta)
	_update_yaw(delta)
	var on_floor := is_on_floor()
	if on_floor:
		coyote = COYOTE
		air_jumps = 1
		wall_jumps = 2
	if input.jump_pressed:
		jump_buffer = BUFFER
	blocking = cls == "vanguard" and input.shoot_held and can_act() and not lost.has("arm_r") and state in ["move", "slide"]

	# Dégagement : un dash (ou une parade) casse l'étourdissement d'un coup normal
	if stun_t > 0.0 and not hard_stun and not dead and game.fighting and state_t > 0.0:
		if input.dash_pressed and can_dash() and spend(dash_cost()):
			stun_t = 0.0
			invuln = maxf(invuln, 0.25)
			game.fx.ring(hurt_center(), 2.0, data.glow, 0.2)
			_set_state("move")
			_start_dash(wish_dir())
		elif input.parry_pressed and parry_cd <= 0.0 and spend(MechData.ENERGY.parry):
			stun_t = 0.0
			_set_state("parry")
			parried = false
	if stun_t > 0.0:
		if state != "dead":
			state = "move"
		_apply_gravity(delta)
		_friction(delta, 10.0 if on_floor else 1.5)
	else:
		match state:
			"move": _st_move(delta, on_floor)
			"dash": _st_dash(delta)
			"slide": _st_slide(delta, on_floor)
			"melee": _st_melee(delta, on_floor)
			"slam": _st_slam(delta, on_floor)
			"parry": _st_parry(delta, on_floor)
			"dead":
				_apply_gravity(delta)
				_friction(delta, 4.0 if on_floor else 0.5)
	if can_act() and state in ["move", "slide"]:
		_weapons()
	if flame_t > 0.0:
		_flame(delta)
	_kin_move(delta)

	var now_floor := is_on_floor()
	if now_floor and not was_on_floor:
		# Atterrissage lourd : écrasement, poussière, tremblement
		var impact := clampf(fall_speed / 34.0, 0.0, 1.0) * mass
		squash = maxf(squash, impact)
		game.fx.burst(global_position + Vector3.UP * 0.1, Color(0.55, 0.45, 0.4), int(6 + impact * 14), 4.0 + impact * 6.0, 0.3 + impact * 0.2, 0.45, false)
		game.sfx.play("land", global_position, -8.0 + impact * 8.0)
		if impact > 0.45:
			game.sfx.play("step", global_position, impact * 4.0)
			game.fx.ring(global_position + Vector3.UP * 0.15, 2.0 + impact * 2.5, Color(0.7, 0.6, 0.5), 0.3)
			game.shake_at(global_position, impact * 0.55)
			velocity.x *= 0.55
			velocity.z *= 0.55
	if not now_floor:
		fall_speed = maxf(0.0, -velocity.y)
	was_on_floor = now_floor
	if now_floor:
		pass
	if global_position.y < -25.0:
		global_position = Vector3(0, 6, 0)
		velocity = Vector3.ZERO
		take_hit(max_hp * 0.1, Vector3.ZERO, 0.0, null)


func _timers(delta: float) -> void:
	state_t += delta
	invuln = maxf(0.0, invuln - delta)
	stun_t = maxf(0.0, stun_t - delta)
	parry_cd = maxf(0.0, parry_cd - delta)
	chain_t = maxf(0.0, chain_t - delta)
	stun_immune = maxf(0.0, stun_immune - delta)
	melee_cd = maxf(0.0, melee_cd - delta)
	riposte_t = maxf(0.0, riposte_t - delta)
	shot_cd = maxf(0.0, shot_cd - delta)
	special_cd = maxf(0.0, special_cd - delta * (0.6 if lost.has("reactor") else 1.0))
	dash_lock = maxf(0.0, dash_lock - delta)
	jam_t = maxf(0.0, jam_t - delta)
	frenzy_t = maxf(0.0, frenzy_t - delta)
	if reload_t > 0.0 and jam_t <= 0.0:
		reload_t -= delta * (1.4 if legless() else 1.0)
		if reload_t <= 0.0:
			ammo = data.mag
			if game:
				game.sfx.play("reload", global_position)
	coyote -= delta
	jump_buffer -= delta
	since_hit += delta
	flash = maxf(0.0, flash - delta * 6.0)
	recoil = maxf(0.0, recoil - delta * 4.0)
	_regen_en(delta)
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
				heat = maxf(0.0, heat - 13.0 * delta * (0.5 if lost.has("reactor") else 1.0))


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
	var spd: float = data.speed * speed_mult()
	var target_v := wish * spd
	var h := Vector3(velocity.x, 0, velocity.z)
	var accel := (GROUND_ACCEL if on_floor else AIR_ACCEL) / mass
	if wish.length() < 0.1 and on_floor:
		accel *= 1.4 # freinage un peu plus franc que l'accélération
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
		boosting = false
		return
	var legs := legs_lost()
	# Propulseurs dorsaux : maintenir saut en l'air (après les sauts) pour planer
	boosting = false
	if not on_floor and input.jump_held and air_jumps == 0 and jump_buffer <= 0.0 and velocity.y < 2.0 and en > 0.0 and en_lock <= 0.0:
		boosting = true
		spend(MechData.ENERGY.boost_per_s * delta)
		velocity.y = move_toward(velocity.y, 1.5, 70.0 * delta)
		if randf() < 0.8:
			var back := global_position + Vector3.UP * 2.0 - facing() * 0.8
			game.fx.stream(back, Vector3(randf_range(-1, 1), -12.0, randf_range(-1, 1)), data.glow, 0.35, 0.25)
		if randf() < 0.15:
			game.sfx.play("dash", global_position, -14.0)
	if input.parry_pressed and parry_cd <= 0.0 and spend(MechData.ENERGY.parry):
		_set_state("parry")
		parried = false
		game.sfx.play("clack", global_position)
		return
	if jump_buffer > 0.0:
		if legs >= 2:
			# Plus de jambes : bond aux propulseurs (coûte un dash ou de l'énergie)
			if (on_floor or coyote > 0.0) and can_dash() and spend(dash_cost()):
				velocity = wish * 14.0 + Vector3.UP * data.jump * 0.75
				jump_buffer = 0.0
				game.fx.burst(global_position + Vector3.UP * 0.5, data.glow, 12, 6.0, 0.3, 0.3)
				game.sfx.play("dash", global_position)
		elif coyote > 0.0:
			_jump(1.0 if legs == 0 else 0.75)
		elif is_on_wall_only() and wall_jumps > 0 and legs == 0:
			wall_jumps -= 1
			var n := wall_normal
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
	# Dash (les propulseurs marchent même sans jambes)
	if input.dash_pressed and can_dash() and spend(dash_cost()):
		_start_dash(wish)
		return
	# Glissade / plongeon
	if input.slide_pressed:
		if on_floor and legs < 2:
			_start_slide(wish)
			return
		elif not on_floor:
			velocity.y = -34.0
	if input.slide_held and on_floor and legs < 2 and state_t > 0.05 and Vector3(velocity.x, 0, velocity.z).length() > data.speed * 1.2:
		_start_slide(wish)
		return
	# Corps à corps
	if input.melee_pressed and melee_cd <= 0.0:
		if not on_floor and _height_above_ground() > 2.2:
			_set_state("slam")
			velocity = aim_flat() * 6.0 + Vector3.DOWN * 46.0
			game.sfx.play("swing", global_position)
		else:
			combo = 0
			_start_melee("normal")
		return
	# Lame secondaire : le bouton de tir frappe quand le bras armé est perdu
	if lost.has("arm_r") and input.shoot_held and shot_cd <= 0.0:
		shot_cd = 0.45
		combo = 0
		_start_melee("stab")
		return
	if input.special_pressed and special_cd <= 0.0 and overheat <= 0.0 and jam_t <= 0.0:
		if spend(MechData.ENERGY.special):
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
	var side := aim_flat().cross(Vector3.UP) * (1.0 if game.rng.randf() < 0.5 else -1.0)
	dash_dir = (wish if wish.length() > 0.2 else side).normalized()
	invuln = 0.13
	_set_state("dash")
	game.fx.burst(global_position + Vector3.UP * 1.2, data.glow, 8, 6.0, 0.25, 0.25)
	game.sfx.play("dash", global_position)


func _st_dash(_delta: float) -> void:
	var spd: float = data.dash_speed * (0.75 if legless() else 1.0)
	velocity = dash_dir * spd
	if randf() < 0.6:
		game.fx.burst(global_position + Vector3.UP * randf_range(0.5, 2.0), data.glow, 1, 0.5, 0.3, 0.2)
	if state_t >= DASH_TIME:
		velocity = dash_dir * data.speed * speed_mult() * 1.35
		_set_state("move")
		return
	# Annulations : saut pendant le dash = dash-saut avec élan
	if input.jump_pressed and legs_lost() < 2 and (is_on_floor() or air_jumps > 0):
		if not is_on_floor():
			air_jumps -= 1
		velocity = dash_dir * spd * 0.62
		velocity.y = data.jump * 0.95
		_set_state("move")
		game.sfx.play("jump", global_position)
	elif input.melee_pressed:
		combo = 0
		_start_melee("normal")


func _start_slide(wish: Vector3) -> void:
	var h := Vector3(velocity.x, 0, velocity.z)
	slide_dir = wish if wish.length() > 0.2 else (h.normalized() if h.length() > 1.0 else aim_flat())
	var spd := maxf(h.length(), data.speed * speed_mult() * 1.75)
	velocity = slide_dir * spd
	_set_state("slide")
	game.sfx.play("slide", global_position)


func _st_slide(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var h := Vector3(velocity.x, 0, velocity.z)
	var spd := move_toward(h.length(), data.speed * 0.9 * speed_mult(), 14.0 * delta)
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
		velocity.x *= 1.12
		velocity.z *= 1.12
		_jump(0.88)
		_set_state("move")
		return
	if input.dash_pressed and can_dash() and spend(dash_cost()):
		_start_dash(wish)
		return
	if input.melee_pressed:
		combo = 0
		_start_melee("normal")
		return
	if state_t > SLIDE_TIME and not input.slide_held:
		_set_state("move")
	elif state_t > SLIDE_TIME * 1.8:
		_set_state("move")


func _st_parry(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	_friction(delta, 14.0 if on_floor else 2.0)
	if state_t >= PARRY_TIME:
		# Parade ratée = longue récupération : pas de spam de parade non plus
		parry_cd = 0.25 if parried else 0.9
		_set_state("move")


func _start_melee(kind: String) -> void:
	melee_kind = kind
	# Bras de mêlée arraché : coup de pied (sauf bras-lame organique)
	if kind == "normal" and lost.has("arm_l") and not arm_blade:
		melee_kind = "kick" if legs_lost() < 2 else "stab"
	_set_state("melee")
	melee_hit = false
	combo_queued = false
	var to_t := target.global_position - global_position if is_instance_valid(target) else Vector3.ZERO
	to_t.y = 0
	lunge = to_t.length() > 0.1 and to_t.normalized().dot(aim_flat()) > 0.75 and dist_to_target() < (data.lunge if melee_kind == "normal" else 6.0)
	game.sfx.play("swing", global_position)


func _melee_range() -> float:
	match melee_kind:
		"kick": return 2.6
		"stab": return 3.0
	return data.melee_range + (0.8 if frenzy_t > 0.0 else 0.0)


func _st_melee(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var d := dist_to_target()
	var rng := _melee_range()
	var dur := 0.36 if combo < 2 else 0.5
	if melee_kind != "normal":
		dur = 0.4
	if state_t < 0.13 and lunge and d > rng * 0.75 and legs_lost() < 2:
		var dir := (target.global_position - global_position)
		dir.y = 0
		var ls := 26.0 * (0.6 if legs_lost() == 1 else 1.0)
		velocity.x = dir.normalized().x * ls
		velocity.z = dir.normalized().z * ls
	else:
		_friction(delta, 9.0 if on_floor else 2.0)
	if not melee_hit and state_t >= 0.11:
		melee_hit = true
		_melee_check(d, rng)
	if input.melee_pressed and state_t > 0.08 and melee_kind == "normal":
		combo_queued = true
	if input.dash_pressed and can_dash() and state_t > 0.12 and spend(dash_cost()):
		_start_dash(wish_dir())
		return
	if state_t >= dur * (0.62 if combo_queued else 1.0):
		if combo_queued and combo < 2:
			combo += 1
			_start_melee("normal")
		else:
			if combo >= 2:
				melee_cd = 0.45 # récupération après le coup final
			combo = 0
			_set_state("move")


func _melee_check(d: float, rng: float) -> void:
	if not is_instance_valid(target) or d > rng + 0.8:
		return
	var to := (target.global_position - global_position)
	to.y = 0
	if to.length() > 0.1 and to.normalized().dot(facing()) < 0.3:
		return
	var dmg: float = data.melee_dmg[combo]
	var finisher := combo == 2 and melee_kind == "normal"
	match melee_kind:
		"kick": dmg = data.melee_dmg[0] * 0.45
		"stab": dmg = 40.0
	if frenzy_t > 0.0:
		dmg *= 1.6
	if riposte_t > 0.0:
		dmg *= 1.6 # riposte après une parade parfaite
		riposte_t = 0.0
	dmg *= power_mult()
	var knock := to.normalized() * (17.0 if finisher else 5.0) + Vector3.UP * (9.0 if finisher else 2.0)
	var stun := 0.55 if finisher else 0.3
	if cls == "heavy" and finisher:
		knock *= 1.35
	var hit_pos := target.random_hit_point(finisher)
	if target.take_hit(dmg, knock, stun, self, hit_pos, to.normalized()):
		if finisher:
			apply_effect(target, 1.0)
		game.hitstop(0.17 if finisher else 0.085)
		game.shake_at(hit_pos, 0.95 if finisher else 0.45)
		game.fx.flash(hit_pos, data.glow, 2.5 if finisher else 1.5)
		if finisher:
			game.fx.ring(hit_pos, 2.5, data.glow, 0.25)
			game.sfx.play("boom", hit_pos, -6.0)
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
			if target.take_hit(70.0 * power_mult(), push.normalized() * 10.0 + Vector3.UP * 13.0, 0.5, self, target.random_hit_point(true), Vector3.DOWN):
				game.hitstop(0.08)
	_friction(delta, 20.0)
	if state_t > 10.25:
		_set_state("move")


# ---------------------------------------------------------------- armes

func _weapons() -> void:
	if cls == "vanguard" or lost.has("arm_r"):
		return
	if not input.shoot_held or shot_cd > 0.0 or reload_t > 0.0 or not is_instance_valid(target):
		return
	if id == "therm" and overheat > 0.0:
		return
	if cls == "recon" and get_tree().get_nodes_in_group("drone").size() >= 4:
		return
	var mz := muzzle()
	var aim := aim_point()
	if radar_down():
		# Radar perturbé : la visée part dans les choux
		aim += Vector3(game.rng.randf_range(-1.8, 1.8), game.rng.randf_range(-1.2, 1.2), game.rng.randf_range(-1.8, 1.8))
	var dir := (aim - mz).normalized()
	match cls:
		"assault":
			dir = (dir + _spread(0.015)).normalized()
			_spawn("bullet", mz, dir * 110.0, 26.0)
			game.sfx.play("rail", mz, -6.0)
		"heavy":
			dir = (dir + _spread(0.04)).normalized()
			_spawn("heavy_bullet", mz, dir * 95.0, 10.0)
			game.sfx.play("zap", mz, -2.0)
		"sniper":
			_spawn("rail", mz, dir * 260.0, 160.0)
			game.sfx.play("rail", mz)
			game.sfx.play("boom", mz, -8.0)
			game.fx.arc(mz, mz + dir * 6.0, data.glow)
		"recon":
			var dr := Drone.new()
			game.world.add_child(dr)
			dr.setup(game, self, mz)
			game.sfx.play("hook", mz)
		"artillery":
			var top := global_position + Vector3.UP * 3.2 - facing() * 0.4
			for i in 3:
				var goal := aim + Vector3(game.rng.randf_range(-2.5, 2.5), 0, game.rng.randf_range(-2.5, 2.5))
				goal.y = target.global_position.y + 0.3
				var flat := goal - top
				var dy := flat.y
				flat.y = 0
				var t := 1.15 + flat.length() * 0.018 + i * 0.12
				var v := flat / t
				v.y = (dy + 0.5 * 30.0 * t * t) / t
				_spawn("mortar", top + Vector3(game.rng.randf_range(-0.3, 0.3), 0, 0), v, 48.0)
			game.sfx.play("boom", top, -4.0)
			mz = top
	shot_cd = data.shot_cd
	recoil = 1.0
	if id == "therm":
		_add_heat(data.heat)
	# Recul : le mecha est repoussé, la caméra encaisse, gros flash au canon.
	var kick: float = data.recoil
	var back := -aim_flat()
	velocity += back * kick * (0.3 if legless() else 1.0)
	if not is_on_floor():
		velocity.y += kick * 0.35
	game.fx.flash(mz, data.glow, 0.5 + kick * 0.07)
	if kick > 2.0:
		game.fx.burst(mz, Color(0.35, 0.3, 0.3), 5, 3.0, 0.35, 0.5, false)
	game.kick(self, kick / 11.0)
	ammo -= 1
	if ammo <= 0:
		reload_t = data.reload
		game.sfx.play("clack", global_position)


func _spread(s: float) -> Vector3:
	return Vector3(game.rng.randf_range(-1, 1), game.rng.randf_range(-1, 1), game.rng.randf_range(-1, 1)) * s


func _add_heat(v: float) -> void:
	heat += v
	if heat >= 100.0:
		heat = 100.0
		overheat = 2.4
		flame_t = 0.0
		game.sfx.play("overheat", global_position)
		game.fx.burst(global_position + Vector3.UP * 2.4, Color(1, 0.4, 0.1), 16, 7.0, 0.3, 0.5)
		game.part_event(self, "overheat")


func _spawn(kind: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	game.spawn_projectile(self, kind, pos, v, dmg)


func _special() -> void:
	special_cd = data.special_cd
	match id:
		"bio":
			# Sacrifice : arrache sa propre structure pour une frénésie
			hp = maxf(1.0, hp - max_hp * 0.12)
			part_hp["torso"] -= max_hp * 0.08
			if part_hp["torso"] <= 0.0 and not lost.has("torso"):
				_break("torso", Vector3.ZERO)
			frenzy_t = 6.0
			if lost.has("arm_l") and not arm_blade:
				# membre transformable : un bras-lame repousse sur le moignon
				arm_blade = true
				var st := _stump_of("arm_l")
				if st:
					MechModel.blade(st, self, true)
			game.fx.burst(global_position + Vector3.UP * 1.6, Color(0.8, 0.1, 0.1), 24, 8.0, 0.3, 0.6, false)
			game.fx.ring(global_position + Vector3.UP * 0.3, 4.0, Color(1, 0.2, 0.1), 0.3)
			game.sfx.play("hook", global_position)
			game.shake_at(global_position, 0.4)
		"elec":
			var c := global_position + Vector3.UP * 1.2
			game.fx.ring(c, 10.0, data.glow, 0.4)
			game.fx.ring(c + Vector3.UP * 0.8, 8.0, Color(1, 1, 1), 0.3)
			game.sfx.play("emp", c)
			invuln = 0.25
			if dist_to_target() < 10.0:
				game.fx.arc(c, target.hurt_center(), data.glow)
				game.fx.arc(c, target.hurt_center(), Color(1, 1, 1))
				if target.take_hit(50.0 * power_mult(), Vector3.UP * 4.0, 0.6, self):
					target.jam_t = 3.5
					target.dash_lock = 3.5
					game.hitstop(0.08)
		"therm":
			flame_t = 2.0
			flame_tick = 0.0
			game.sfx.play("charge", global_position)


func _flame(delta: float) -> void:
	flame_t -= delta
	flame_tick -= delta
	if dead or stun_t > 0.0 or overheat > 0.0:
		flame_t = 0.0
		return
	if flame_tick > 0.0:
		return
	flame_tick = 0.05
	var dir := aim_dir()
	var src := global_position + Vector3.UP * 1.9 + aim_flat() * 1.3
	for i in 3:
		var v := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.18 + Vector3.UP * 0.05).normalized() * randf_range(14.0, 20.0)
		game.fx.stream(src, v, Color(1.0, randf_range(0.3, 0.7), 0.1), 0.45, 0.5)
	if randf() < 0.3:
		game.sfx.play("slide", src, -8.0)
	_add_heat(1.3)
	if is_instance_valid(target):
		var to := target.hurt_center() - src
		if to.length() < 9.0 and to.normalized().dot((dir + Vector3.UP * 0.05).normalized()) > 0.75:
			if target.take_hit(8.0 * power_mult(), dir * 2.0, 0.0, self, target.random_hit_point(), dir):
				target.burn = maxf(target.burn, 2.5)


# ---------------------------------------------------------------- animation

## Orientation du châssis (simulation : sert aux parades et au corps à corps).
func _update_yaw(delta: float) -> void:
	var want := aim_yaw
	if look_dir != Vector3.ZERO:
		want = atan2(look_dir.x, look_dir.z)
	if radar_down() and look_dir == Vector3.ZERO:
		want += sin(game.tick * 0.067) * 0.25
	yaw = lerp_angle(yaw, want, clampf(16.0 / mass * delta, 0.0, 1.0))


func _process(delta: float) -> void:
	if model == null:
		return
	if game and game.frozen():
		return
	if game and not dead:
		_leak(delta)
	var h := Vector3(velocity.x, 0, velocity.z)
	var local := h.rotated(Vector3.UP, -yaw)
	var spd := h.length()
	var lean_x := clampf(local.z * 0.012, -0.35, 0.35)
	var lean_z := clampf(-local.x * 0.012, -0.35, 0.35)
	var on_floor := is_on_floor()
	var old_phase := walk_phase
	walk_phase += delta * spd * 0.55 * (1.0 if local.z >= 0.0 else -1.0)
	# Pas lourds : un « boum » à chaque pied posé
	if on_floor and spd > 2.0 and floori(walk_phase / PI) != floori(old_phase / PI) and state == "move" and legs_lost() < 2 and game:
		game.sfx.play("step", global_position, -12.0 + mass * 6.0)
		if mass > 1.1:
			game.shake_at(global_position, 0.06 * mass)
		if randf() < 0.6:
			game.fx.burst(global_position + Vector3.UP * 0.1, Color(0.5, 0.45, 0.4), 2, 2.0, 0.3, 0.3, false)
	var swing := sin(walk_phase) * clampf(spd / 8.0, 0.0, 1.0) * 0.75
	var body_y := absf(sin(walk_phase)) * 0.12 * clampf(spd / 8.0, 0.0, 1.0)
	var leg_a_l := swing
	var leg_a_r := -swing
	var knee_l_a := maxf(0.0, -sin(walk_phase)) * 0.8 * clampf(spd / 8.0, 0.0, 1.0)
	var knee_r_a := maxf(0.0, sin(walk_phase)) * 0.8 * clampf(spd / 8.0, 0.0, 1.0)
	var arm_l_x := -0.2 + swing * 0.3
	var arm_r_x := -1.45 - recoil * 0.9
	if reload_t > 0.0:
		arm_r_x = -0.4 + sin(reload_t * 9.0) * 0.25
	if cls == "vanguard":
		arm_r_x = -1.55 if blocking else -0.9
	var torso_y := 0.0
	var roll := 0.0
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
			match melee_kind:
				"normal":
					torso_y = lerpf(-1.2, 1.0, t) * (1.0 if combo != 1 else -1.0)
					arm_l_x = lerpf(-2.6, -0.6, t) if combo != 2 else lerpf(-3.0, 0.4, t)
				"kick":
					leg_a_r = lerpf(0.0, 1.6, t)
					knee_r_a = lerpf(1.2, 0.0, t)
					lean_x = -0.3
				"stab":
					torso_y = lerpf(0.9, -0.4, t)
					arm_r_x = lerpf(-0.6, -1.7, t)
			if melee_kind == "normal":
				lean_x = 0.25
		"parry":
			# bras croisés devant le cockpit
			arm_l_x = -1.5
			arm_r_x = -1.5
			torso_y = 0.25
			lean_x = -0.15
			knee_l_a = 0.5
			knee_r_a = 0.5
		"slam":
			arm_l_x = -2.8
			lean_x = 0.5
			knee_l_a = 1.4
			knee_r_a = 1.4
		"dead":
			lean_x = -1.2
			body_y = -1.0
			roll = 0.4
	if flame_t > 0.0:
		lean_x = 0.15
		torso_y = sin(Time.get_ticks_msec() * 0.01) * 0.15
	if stun_t > 0.0 and not dead:
		roll = sin(Time.get_ticks_msec() * 0.03) * 0.2
		lean_x = -0.3
	# Démembrement : on boite, ou on rampe sur le torse
	var model_y := 0.0
	match legs_lost():
		1:
			roll += 0.12 * (1.0 if lost.has("leg_r") else -1.0)
			body_y -= 0.15 + absf(sin(walk_phase * 2.0)) * 0.12
		2:
			model_y = -1.15
			lean_x = 0.35 + sin(walk_phase * 2.0) * 0.1
			arm_l_x = -1.0 + sin(walk_phase) * 0.6
	var k := clampf(18.0 / sqrt(mass) * delta, 0.0, 1.0)
	# Encaissement et écrasement à l'atterrissage (appliqués sans lissage)
	hit_jerk = maxf(0.0, hit_jerk - delta * 4.0)
	squash = maxf(0.0, squash - delta * 2.2)
	lean_x -= hit_jerk * 0.45
	roll += hit_side * hit_jerk * 0.3
	body_y -= squash * 0.55 + hit_jerk * 0.15
	if boosting:
		lean_x += 0.2
	model.rotation.y = yaw
	model.rotation.x = lerpf(model.rotation.x, lean_x, k)
	model.rotation.z = lerpf(model.rotation.z, lean_z + roll, k)
	model.position.y = lerpf(model.position.y, model_y, k)
	hips.position.y = lerpf(hips.position.y, 1.5 + body_y, clampf(k * 2.0, 0.0, 1.0))
	torso.rotation.y = lerpf(torso.rotation.y, torso_y, k)
	leg_l.position.y = hips.position.y
	leg_r.position.y = hips.position.y
	leg_l.rotation.x = lerpf(leg_l.rotation.x, -leg_a_l, k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -leg_a_r, k)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, knee_l_a, k)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, knee_r_a, k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_l_x, k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_r_x, k)
	var arm_s := 1.45 if frenzy_t > 0.0 else 1.0
	arm_l.scale = arm_l.scale.lerp(Vector3.ONE * arm_s, k)
	# Clignotement : blanc quand touché, couleurs d'état sinon
	var fc := Color(1, 1, 1, flash * 0.9)
	if flash <= 0.0:
		if overheat > 0.0:
			fc = Color(1, 0.3, 0.05, 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.02))
		elif frenzy_t > 0.0:
			fc = Color(1, 0.1, 0.05, 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.03))
		elif jam_t > 0.0:
			fc = Color(0.4, 0.9, 1, 0.15 + 0.25 * float(randf() < 0.3))
		elif stun_t > 0.0:
			fc = Color(1, 1, 0.6, 0.2)
		elif invuln > 0.0:
			fc = Color(data.glow, 0.5)
		elif poison > 0.0:
			fc = Color(0.4, 1, 0.2, 0.2)
		else:
			fc = Color(0, 0, 0, 0)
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
