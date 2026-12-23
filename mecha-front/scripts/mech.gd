class_name Mech
extends Node3D
## Le mecha n'utilise pas le moteur physique de Godot : ses collisions sont
## calculées ici (capsule contre boîtes du décor), pour qu'un combat se rejoue
## à l'identique à partir des seules commandes (base du jeu en ligne).
## Un mecha : déplacements nerveux (dash, double saut, saut mural, glissade,
## plongeon), corps à corps en combo, tir de classe, spéciale de famille,
## et dégâts localisés : chaque pièce peut être arrachée, avec ses
## conséquences, mais le combat continue jusqu'au bout.

const GRAVITY := 45.0
const GROUND_ACCEL := 120.0 # divisé par la masse : les mechas lourds ont de l'inertie
const AIR_ACCEL := 46.0
const DASH_TIME := 0.17
const SLIDE_TIME := 0.7
const COYOTE := 0.1
const BUFFER := 0.13
const PART_DMG := 1.5 # les pièces cassent avant que le mecha ne meure

## Classes à arme de corps à corps : le TIR frappe avec l'arme à deux mains
## (pas de projectile). [cadence, dégâts, allonge]
## Dégâts au corps à corps des mechas à distance (sans arme de mêlée)
const RANGED_MELEE := 0.5
var trig_prev := false # gâchette déjà enfoncée à l'image précédente (mêlée)
const MELEE_WEAPON := {
	"striker": [0.36, 58.0, 3.0], "ronin": [0.42, 60.0, 3.6], "vanguard": [0.55, 58.0, 3.8],
	"brawler": [0.58, 70.0, 3.5], "titan": [0.68, 83.0, 4.3],
}

var game
var id := "" # famille : bio, elec, therm
var cls := "" # classe : brawler, gunner, striker (et les anciennes, pour plus tard)
var data: Dictionary
var player_index := 0
# Collisions maison
const RADIUS := 0.8
const BODY_H := 2.8
var velocity := Vector3.ZERO
var on_floor_now := false
var on_wall_now := false
var wall_normal := Vector3.ZERO
var floor_normal := Vector3.UP
var guard_bl := 0.0 # 1 = mains ramenées devant le buste (garde d'arme de corps à corps)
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
## Surchauffe : chaque action de mobilité chauffe le mecha. À 100 il surchauffe :
## plus de dash, propulseurs, parade ni spéciale le temps de refroidir.
## (en = marge restante avant surchauffe, gardée pour l'IA et le réseau)
var en: float:
	get:
		return 100.0 - heat
var en_delay := 0.0
var dash_lock := 0.0
var dash_dir := Vector3.ZERO
var air_jumps := 1
var wall_jumps := 2
## Course sur les murs : en l'air, collé à un mur en allant vite, on court dessus
var wallrun := false
var wallrun_t := 0.0
var wallrun_side := 0.0 # -1 mur à gauche, 1 mur à droite (inclinaison visuelle)
var coyote := 0.0
var jump_buffer := 0.0
var melee_buf := 0.0 # coup demandé un peu trop tôt : il part dès que possible
var heavy_buf := 0.0
var shot_cd := 0.0
var special_cd := 0.0
var combo := 0
var combo_queued := false
var melee_hit := false
var melee_kind := "normal" # normal, kick, stab
var since_hit := 99.0
var ammo := 3
var reload_t := 0.0
## Rechargement actif : appuyer sur RECHARGER pendant la zone claire de la barre
const RELOAD_WIN := Vector2(0.42, 0.6)
var reload_tried := false
var shoot_lock := false # rechargement fait avec TIR : pas de tir avant d'avoir relâché
var shoot_prev := false # TIR enfoncé à l'image précédente (tir réappuyé = rechargement actif)
var held_part := "" # bras ennemi ramassé, à lancer avec ARME 2
var hot_mag := false # chargeur « parfait » : +25 % de dégâts
var reload_fb := 0.0 # retour visuel (1 = réussi, -1 = raté)
var reload_vis := 0 # étape visuelle du rechargement : 0 rien, 1 éjection faite, 2 culasse claquée
var heat := 0.0 # thermique
var overheat := 0.0
var jam_t := 0.0 # brouillage subi
var frenzy_t := 0.0 # bio : sacrifice
var berserk_t := 0.0 # Reaper : berserk
var cloak_t := 0.0 # Spectre : camouflage
var blind_t := 0.0 # visée brouillée (fumigène, camouflage adverse)
var burst_left := 0 # Spectre : rafale en cours
var burst_t := 0.0
var spin := 0.0 # Reaper : montée en régime de la mitrailleuse
var wcharge := 0.0 # Lancer : charge du canon
var orb_at := Vector3.ZERO # Lancer : frappe orbitale
var orb_t := -1.0
var storm_t := 0.0 # Tesla : tempête
var storm_tick := 0.0
var wall_t := 0.0 # Breacher : bouclier déployé
var leap_on := false # Titan : saut écrasant en cours
var quake_t := -1.0 # Titan : séisme
var quake_n := 0
var plasma_rain := 0 # Warden : orbes restants
var plasma_at := Vector3.ZERO
var plasma_t := 0.0
var counter_t := 0.0 # Blade : posture de contre (parade parfaite automatique)
var fortress_t := 0.0 # Heavy : forteresse (dégâts réduits, inébranlable)
var overdrive_t := 0.0 # Hybrid : surcharge
var barrage_t := -1.0 # Artillery : barrage en préparation
var barrage_at := Vector3.ZERO
var ram_dir := Vector3.ZERO
var melee_track := false # le coup s'oriente vers l'adversaire (aimantation)
var swing_n := 0 # visuel : alterne les trajectoires des frappes au TIR
# Coupe d'épée (visuel) : temps écoulé, trajectoire, direction de départ.
var cut_t := -1.0
var cut_pat := 0
var cut_from := Vector3(0, 0, 1)
var cutting := false
var cut_dir := Vector3(0, 0, 1)
var cut_tan := Vector3(1, 0, 0)
var slash_done := false # visuel : arc de la lame déjà tracé pour ce coup
var pad_cd := 0.0 # tremplin : délai avant de pouvoir être relancé
var trail_t := 0.0 # visuel : cadence des traînées de vitesse
var aura: MeshInstance3D # visuel : bulle de Forteresse / aura de Surcharge
var aura_mat: ShaderMaterial
var plate: MeshInstance3D # visuel : écran de contre du Blade
var plate_mat: ShaderMaterial
var callout := "" # nom de capacité affiché au-dessus du mecha
var callout_t := 0.0
var ram_hit := false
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
var last_hit_by: Mech = null # dernier attaquant (classement : kills, chutes)
var serial := "" # numéro peint (hangar), vide = celui de la classe
var emblem_kind := [0, 0, 0] # stickers : torse, épaule gauche, jambe droite
var team := 0 # équipe (chacun pour soi : son propre numéro)
var locked := false # verrouillage manuel sur l'adversaire (3 s, puis 10 s de recharge)
var lock_t := 0.0
var lock_cd := 0.0
# Poids
var mass := 1.0
var boosting := false
var fall_speed := 0.0
var squash := 0.0
var step_phase := 0.0
var lunge := false
# Phase 1 : attaque lourde / chargée, projection, garde, arme secondaire
var heavy_charge := 0.0
var heavy_charging := false
var heavy_strike := -1.0
var heavy_landed := false
var throw_ok := false
var held_by: Mech = null
var sec_cd := 0.0
var ds_dir := Vector3.ZERO
var ds_hit := false
var guarding := false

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
var reactor_home := Vector3.INF # position de repos du réacteur (visuel de surchauffe)
var reactor_out := 0.0
var reactor_core: Node3D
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
var hover_t := 0.0
var liftoff_t := 0.0
var liftoff_acc := 0.0
var sway := Vector2.ZERO # inertie visuelle du châssis
var sway_v := Vector2.ZERO
var sway_prev := Vector3.ZERO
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
	# peinture choisie au hangar (couleurs, numéro, emblème) : purement visuelle
	if g.has_method("paint_of"):
		var pt: Array = g.paint_of(idx, klass)
		if pt[0] is Array:
			data.color = pt[0][0]
			data.color2 = pt[0][1]
		serial = pt[1]
		emblem_kind = pt[2] if typeof(pt[2]) == TYPE_ARRAY else [int(pt[2]), 0, 0]
		if pt.size() > 3 and pt[3] is Color:
			data.glow = pt[3]
	team = idx
	max_hp = data.hp
	hp = max_hp
	_rebuild_model()
	shadow = PS1.part(self, "cyl", Vector3(1.0, 0.02, 0), Vector3(0, 0.05, 0), PS1.material(Color(0.02, 0.01, 0.03), "concrete"))
	shadow.top_level = true


func reset_round(pos: Vector3, face: Vector3) -> void:
	trig_prev = false
	global_position = pos
	velocity = Vector3.ZERO
	last_hit_by = null
	hp = max_hp
	dead = false
	state = "move"
	stun_t = 0.0
	parry_cd = 0.0
	riposte_t = 0.0
	invuln = 0.0
	poison = 0.0
	burn = 0.0
	dash_lock = 0.0
	ammo = data.mag
	reload_t = 0.0
	reload_tried = false
	hot_mag = false
	shoot_prev = false
	shoot_lock = false
	melee_buf = 0.0
	heavy_buf = 0.0
	reload_fb = 0.0
	held_part = ""
	exec_target = null
	wallrun = false
	wallrun_t = 0.0
	heat = 0.0
	overheat = 0.0
	en_delay = 0.0
	jam_t = 0.0
	frenzy_t = 0.0
	berserk_t = 0.0
	liftoff_t = 0.0
	cloak_t = 0.0
	blind_t = 0.0
	burst_left = 0
	spin = 0.0
	wcharge = 0.0
	orb_t = -1.0
	storm_t = 0.0
	wall_t = 0.0
	leap_on = false
	quake_t = -1.0
	plasma_rain = 0
	counter_t = 0.0
	pad_cd = 0.0
	fortress_t = 0.0
	overdrive_t = 0.0
	barrage_t = -1.0
	flame_t = 0.0
	special_cd = 2.0
	sec_cd = 1.0
	held_by = null
	guarding = false
	heavy_charging = false
	shot_cd = 0.0
	combo = 0
	since_hit = 99.0
	arm_blade = false
	yaw = atan2(face.x, face.z)
	aim_yaw = yaw
	aim_pitch = 0.0
	locked = false
	lock_t = 0.0
	lock_cd = 0.0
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
	MechModel.stickers(self, emblem_kind)


# ---------------------------------------------------------------- état des pièces

func legs_lost() -> int:
	return int(lost.has("leg_l")) + int(lost.has("leg_r"))


func legless() -> bool:
	return legs_lost() >= 2


func radar_down() -> bool:
	return lost.has("head") or jam_t > 0.0 or blind_t > 0.0


func power_mult() -> float:
	var m := 1.0
	if id == "therm" and heat >= 60.0:
		m *= 1.3
	if lost.has("reactor"):
		m *= 0.8
	if legless():
		m *= 1.3 # immobilisé, mais toujours dangereux
	if overdrive_t > 0.0:
		m *= 1.35
	if berserk_t > 0.0:
		m *= 1.4
	if cloak_t > 0.0:
		m *= 1.5
	return m


func speed_mult() -> float:
	var m := 1.0
	match legs_lost():
		1: m = 0.62
		2: m = 0.28
	if frenzy_t > 0.0:
		m *= 1.2
	if fortress_t > 0.0:
		m *= 0.8
	if overheat > 0.0:
		m *= 0.45
	if blocking:
		m *= 0.5
	if flame_t > 0.0:
		m *= 0.7
	return m


func armor() -> float:
	return data.armor - (0.35 if lost.has("torso") else 0.0)


## Chauffe : l'action est toujours possible, sauf en surchauffe.
## Atteindre 100 déclenche la surchauffe.
func spend(cost: float) -> bool:
	if overheat > 0.0:
		if game:
			game.sfx.play("clack", global_position, -6.0)
		return false
	_add_heat(cost)
	en_delay = MechData.ENERGY.regen_delay
	return true


## Refroidissement : plus rapide au sol, presque nul juste après un effort.
func _regen_en(delta: float) -> void:
	var E: Dictionary = MechData.ENERGY
	if overheat > 0.0:
		overheat -= delta
		heat = maxf(0.0, heat - 30.0 * delta)
		if game and game.rng.randf() < 0.6:
			game.fx.burst(global_position + Vector3(game.rng.randf_range(-0.6, 0.6), 2.6, game.rng.randf_range(-0.6, 0.6)), Color(0.75, 0.75, 0.78), 1, 3.0, 0.5, 0.8, false)
		return
	if en_delay > 0.0:
		en_delay -= delta
		return
	var r: float = (E.regen_ground if is_on_floor() else E.regen_air) * data.en_regen
	if lost.has("reactor"):
		r *= E.reactor_lost_mult
	heat = maxf(0.0, heat - r * delta)


func dash_cost() -> float:
	return MechData.ENERGY.dash * data.dash_cost


func can_dash() -> bool:
	return dash_lock <= 0.0 and overheat <= 0.0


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
	# TPS : derrière le mecha, centré et en hauteur. La machine entière est
	# visible en bas de l'écran, le viseur reste dégagé au-dessus d'elle.
	var right := aim_flat().cross(Vector3.UP)
	var anchor := global_position + Vector3.UP * (1.3 if legless() else 2.6)
	var back := 8.0 + (mass - 1.0) * 2.5
	return anchor - aim_dir() * back + Vector3.UP * (2.5 + (mass - 1.0) * 0.8) + right * 0.35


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


func _unlock() -> void:
	locked = false
	lock_t = 0.0
	lock_cd = float(MechData.COMBAT.get("lock_cd", 10.0))
	game.sfx.play("menu", global_position, -8.0)


func _update_aim(delta: float) -> void:
	lock_cd = maxf(0.0, lock_cd - delta)
	if input.lock_pressed:
		if locked:
			_unlock()
		elif lock_cd <= 0.0 and not lost.has("head") and is_instance_valid(target) and not target.dead and target.cloak_t <= 0.0 and dist_to_target() < 80.0:
			locked = true
			lock_t = float(MechData.COMBAT.get("lock_time", 3.0))
			game.sfx.play("menu", global_position, -4.0)
	if locked:
		lock_t -= delta
		if lock_t <= 0.0 or lost.has("head") or not is_instance_valid(target) or target.dead or target.cloak_t > 0.0 or dist_to_target() > 90.0:
			_unlock()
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
				floor_normal = nw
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
	if state == "dashstrike" or target.state == "dashstrike" or held_by or target.held_by:
		return # on traverse (dash-tranchant), ou on tient l'autre (projection)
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


## Rien de solide (décor) entre ce mecha et la cible, à hauteur de torse ?
func reach_clear(t: Mech) -> bool:
	var a := global_position + Vector3.UP * 1.5
	var b := t.global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Étoile de bouche : quatre pointes de feu en croix autour du canon, flash
## blanc et onde de choc pour les gros calibres (visuel seulement).
func _muzzle_star(mz: Vector3, d: Vector3, kick: float) -> void:
	if game == null:
		return
	var big := clampf(kick / 7.0, 0.5, 1.9)
	var up := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var s1 := d.cross(up).normalized()
	var s2 := d.cross(s1).normalized()
	game.fx.flash(mz + d * 0.4, Color(1, 0.9, 0.7), 0.7 + big * 0.8)
	game.fx.streak(mz + d * 0.5, d, 1.0 + big * 0.9, Color(1, 0.85, 0.45), 0.06, 0.05 + 0.02 * big)
	for s in [s1, -s1, s2, -s2]:
		game.fx.streak(mz, (s * 0.8 + d * 0.6).normalized(), 0.5 + big * 0.5, Color(1, 0.65, 0.25), 0.05, 0.04 + 0.02 * big)
	if big > 1.0:
		game.fx.ring(mz, 1.2 + big, Color(1, 0.8, 0.5), 0.18)


## Impact d'un coup qui porte : gerbe d'étincelles, éclats de blindage qui
## volent, traits de choc, flash, fumée, et la caméra encaisse (visuel seulement).
func _impact_fx(at: Vector3, dir: Vector3, dmg: float, from: Mech, kind: String) -> void:
	if game == null:
		return
	var p := at if at != Vector3.INF else hurt_center()
	var d := dir
	if d == Vector3.ZERO and from:
		d = p - from.hurt_center()
	d = d.normalized() if d.length() > 0.01 else -facing()
	var melee: bool = from != null and from.state in MELEE_STATES
	var big := clampf(dmg / 55.0, 0.25, 1.6) * (1.3 if melee else 1.0)
	# étincelles brûlantes, projetées surtout vers l'arrière du coup
	game.fx.burst(p - d * 0.3, Color(1, 0.82, 0.4), int(6 + 12 * big), 12.0 + 10.0 * big, 0.07, 0.28)
	# éclats de blindage (couleur du mecha touché)
	game.fx.burst(p, data.color.darkened(0.25), int(2 + 5 * big), 6.0 + 4.0 * big, 0.14 + 0.1 * big, 0.8, false)
	# traits de choc en éventail
	for i in int(3 + big * 3):
		var r := (-d + Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.9), randf_range(-0.8, 0.8))).normalized()
		game.fx.streak(p, r, 0.8 + big * 1.4, Color(1, 0.9, 0.65), 0.1, 0.05 + 0.03 * big)
	game.fx.flash(p, Color(1, 0.85, 0.55), 0.45 + big * 0.7)
	game.fx.smoke(p, Vector3.UP * 1.2 - d * 1.5, Color(0.24, 0.23, 0.23), 0.3, 0.9 + big * 0.8, 0.7)
	if melee or kind in ["heavy", "charged", "throw"]:
		game.fx.ring(p, 1.6 + big * 1.5, Color(1, 1, 1), 0.16)
	game.shake_at(p, 0.12 + 0.3 * big)
	game.punch_at(p, d + Vector3.UP * 0.15, 0.15 + 0.35 * big)


func can_act() -> bool:
	return not dead and stun_t <= 0.0 and game.fighting


## Bout du canon, calculé depuis l'état de simulation seul (jamais depuis le
## modèle animé, qui dépend de l'affichage).
## Début du rechargement : la culasse s'ouvre, les grosses douilles et le chargeur vide tombent.
func _reload_eject() -> void:
	if game == null or lost.has("arm_r"):
		return
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var breech := global_position + Vector3.UP * (1.3 if legless() else 2.2) + right * 1.0 - aim_flat() * 0.2
	var big: float = clampf(data.recoil / 7.0, 0.8, 1.8)
	# le chargeur vide tombe sous le bras
	game.fx.casing(breech + Vector3.DOWN * 0.4, right * 1.5 + Vector3.DOWN * 1.0 + velocity * 0.6, Vector3(0.32, 0.6, 0.3) * big, Color(0.22, 0.22, 0.24), 3.5)
	game.fx.smoke(breech, Vector3.UP * 1.5 + right, Color(0.4, 0.38, 0.36), 0.2, 0.7 * big, 1.2)
	game.sfx.play("clack", breech, 2.0)


## Fin du rechargement : le nouveau chargeur entre, la culasse claque.
func _reload_slam() -> void:
	if game == null or lost.has("arm_r"):
		return
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var breech := global_position + Vector3.UP * (1.3 if legless() else 2.2) + right * 1.0
	game.fx.burst(breech, Color(1, 0.85, 0.45), 6, 6.0, 0.1, 0.15)
	game.sfx.play("guard", breech, -4.0)


func muzzle() -> Vector3:
	var base := global_position + Vector3.UP * ((1.3 if legless() else 2.3) - 0.0)
	if lost.has("arm_r"):
		return base + facing() * 1.0
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	return base + right * 0.95 + aim_dir() * muzzle_len


# ---------------------------------------------------------------- dégâts

## 0 = pas de parade, 1 = parade parfaite, 2 = garde (coup encaissé en partie).
func parry_state(from: Mech) -> int:
	if not from:
		return 0
	if counter_t > 0.0 and not dead:
		# Posture de contre : tout coup de face est paré parfaitement
		var tf := from.global_position - global_position
		tf.y = 0
		if tf.length() < 0.1 or tf.normalized().dot(facing()) > -0.1:
			counter_t = 0.0
			riposte_t = maxf(riposte_t, 1.2)
			shout("CONTRE !", 1.0)
			game.fx.ring(hurt_center(), 4.0, Color(1, 1, 1), 0.25)
			return 1
	if state != "parry":
		return 0
	var to_from := from.global_position - global_position
	to_from.y = 0
	if to_from.length() > 0.1 and to_from.normalized().dot(facing()) < -0.1:
		return 0 # dans le dos : pas de parade
	if state_t <= PARRY_PERFECT:
		return 1
	# Parade maintenue : elle reste active (coups normaux et tirs renvoyés),
	# mais un coup LOURD ne se pare qu'au bon moment : sinon il brise la garde.
	if from.state == "heavy" or from.melee_kind == "heavy":
		return 2
	return 1


## Parade parfaite : l'attaquant au corps à corps est sonné, longtemps.
func perfect_parry(from: Mech, at: Vector3) -> void:
	game.stat(self, "parries")
	parried = true
	riposte_t = 1.6
	invuln = maxf(invuln, 0.2)
	heat = maxf(0.0, heat - 25.0)
	overheat = 0.0
	# coup paré : la parade se referme et sa recharge démarre
	parry_cd = MechData.COMBAT.parry_release_cd
	if state == "parry":
		_set_state("move")
	game.hitstop(0.18)
	game.shake_at(at, 0.9)
	var away := -facing()
	velocity += away * 6.0 # le défenseur glisse en arrière sous le choc
	hit_jerk = maxf(hit_jerk, 0.7)
	game.punch_at(at, away + Vector3.UP * 0.2, 0.8)
	for k in 6:
		var sd := facing().cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0)
		game.fx.streak(at, (sd + Vector3.UP * (0.6 - k * 0.2)).normalized(), 4.0, Color(1, 0.95, 0.7), 0.2, 0.1)
	game.sfx.play("guard", at, 6.0)
	game.sfx.play("clack", at, 6.0)
	if from:
		from.hit_jerk = maxf(from.hit_jerk, 1.0)
	game.fx.flash(at, Color(1, 1, 1), 1.6)
	game.fx.ring(at, 3.0, Color(0.9, 0.95, 1.0), 0.25)
	game.fx.burst(at, Color(1, 1, 0.85), 18, 14.0, 0.25, 0.25)
	game.sfx.play("parry", at)
	game.parry_event(self, from)
	if from and from.state in MELEE_STATES:
		from.staggered(self)


## La parade renvoie les dégâts à l'attaquant (au corps à corps).
func _reflect(from: Mech, amount: float) -> void:
	if from == null or from == self or not is_instance_valid(from) or from.dead or amount <= 0.0:
		return
	if from.global_position.distance_to(global_position) > 9.0:
		return # les tirs parés repartent déjà vers le tireur
	var at := from.hurt_center()
	var away := from.global_position - global_position
	away.y = 0
	from.take_hit(amount, away.normalized() * 3.0, 0.0, self, at, away.normalized(), "reflect")
	game.fx.streak(hurt_center() + facing() * 0.8, (at - hurt_center()).normalized(), (at - hurt_center()).length(), Color(1, 0.95, 0.7), 0.25, 0.15)
	game.fx.flash(at, Color(1, 0.9, 0.6), 1.2)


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


const MELEE_STATES := ["melee", "slam", "heavy", "throw", "dashstrike", "ram"]


## kind : "" (normal), "heavy" / "charged" (brise la garde), "throw"
## (projection : ignore parade et garde), "hook" (grappin).
func take_hit(dmg: float, knock: Vector3, stun: float, from: Mech, at := Vector3.INF, dir := Vector3.ZERO, kind := "") -> bool:
	if dead or invuln > 0.0:
		return false
	if from and from != self and from.team == team:
		return false # pas de tir ami
	# corps à corps : pas de coup à travers un mur ou un pilier
	if from and from != self and from.state in MELEE_STATES and from.global_position.distance_to(global_position) < 9.0 and not from.reach_clear(self):
		return false
	var C: Dictionary = MechData.COMBAT
	var broken := false
	var ps := 0 if kind in ["throw", "reflect"] else parry_state(from)
	match ps:
		1:
			perfect_parry(from, hurt_center() + facing() * 0.8)
			_reflect(from, dmg * 1.5)
			return false
		2:
			var gp := hurt_center() + facing() * 0.8
			if kind in ["heavy", "charged"] or not spend(MechData.ENERGY.guard_hit + dmg * 0.1):
				# Garde brisée : un coup lourd (ou plus d'énergie) ouvre la défense
				broken = true
				dmg *= 0.7
				stun = C.guard_break_stun
				_set_state("move")
				game.fx.burst(gp, Color(1, 0.4, 0.2), 14, 10.0, 0.2, 0.3)
				game.fx.ring(gp, 2.5, Color(1, 0.5, 0.2), 0.25)
				game.sfx.play("stagger", global_position)
				game.part_event(self, "guard_break")
			else:
				_reflect(from, dmg * 0.5)
				dmg *= C.guard_mult
				knock *= 0.45 # on encaisse en glissant en arrière
				stun = 0.0
				hit_jerk = maxf(hit_jerk, 0.5)
				game.fx.burst(gp, Color(0.9, 0.9, 1.0), 10, 9.0, 0.15, 0.2)
				for k in 3:
					game.fx.streak(gp, (facing().cross(Vector3.UP) * (k - 1.0) + Vector3.UP * 0.5).normalized(), 2.5, Color(1, 0.9, 0.6), 0.15, 0.08)
				game.shake_at(gp, 0.45)
				game.punch_at(gp, -facing(), 0.45)
				game.sfx.play("guard", global_position, 3.0)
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
	if berserk_t > 0.0:
		dmg *= 1.1
	# Bouclier déployé (Breacher) : encaisse presque tout de face
	if wall_t > 0.0 and from:
		var tf := from.global_position - global_position
		tf.y = 0
		if tf.normalized().dot(facing()) > 0.1 and kind != "throw":
			dmg *= 0.15
			knock *= 0.2
			stun = 0.0
			game.fx.burst(global_position + facing() * 1.8 + Vector3.UP * 1.6, data.glow, 6, 8.0, 0.15, 0.2)
			game.sfx.play("guard", global_position)
	if fortress_t > 0.0 and kind != "throw":
		dmg *= 0.4
		knock *= 0.15
		stun = 0.0
	dmg *= 1.0 - armor()
	hp -= dmg
	if from and from != self:
		last_hit_by = from
		game.stat(from, "dmg", dmg)
	if from and from.cloak_t > 0.0:
		from.cloak_t = 0.0 # frapper fait tomber le camouflage
	since_hit = 0.0
	flash = 1.0
	# À-coup du châssis : plus le coup est gros, plus le mecha encaisse
	hit_jerk = maxf(hit_jerk, clampf(dmg / 50.0, 0.35, 1.0))
	if dir != Vector3.ZERO:
		hit_side = clampf(dir.rotated(Vector3.UP, -yaw).x, -1.0, 1.0)
	var part := _pick_part(at, dir)
	if part == "head" and from and from != self and not (from.state in MELEE_STATES) and kind == "":
		game.challenge(from, "head") # défi : tirs à la tête
	var pm: float = {"heavy": 1.4, "charged": 1.8, "throw": 1.3}.get(kind, 1.0)
	if not blocking or part == "arm_r":
		part_hp[part] -= dmg * PART_DMG * pm
	if from and from.state in MELEE_STATES:
		var ls: float = from.data.lifesteal + (0.3 if from.frenzy_t > 0.0 else 0.0)
		if ls > 0.0:
			from.hp = minf(from.max_hp, from.hp + dmg * ls)
	if legless():
		knock *= 0.3
	# Combo au corps à corps : pas de limite, la victime reste sonnée tant
	# qu'elle ne pare pas (la parade reste possible pendant l'étourdissement).
	if stun_immune > 0.0 and not broken and kind != "throw":
		stun = 0.0
	if knock != Vector3.ZERO:
		velocity = knock
	if stun > 0.0:
		hard_stun = broken or kind == "throw"
		stun_t = maxf(stun_t, stun)
		if state in ["melee", "dash", "slide", "slam", "heavy", "throw", "parry", "dashstrike", "ram"]:
			state = "move"
		combo = 0
	game.on_hit(self, dmg)
	_impact_fx(at, dir, dmg, from, kind)
	# gros calibres : court arrêt sur image (compté en images de simulation)
	if from and not (from.state in MELEE_STATES) and dmg >= 40.0 and kind == "":
		game.hitstop(0.045)
	if part_hp[part] <= 0.0 and not lost.has(part) and hp > 0.0:
		_break(part, knock)
	if hp <= 0.0 and not dead:
		_die(knock)
	return true


func _die(knock: Vector3) -> void:
	hp = 0.0
	dead = true
	state = "dead"
	velocity = knock * 1.5 + Vector3.UP * 10.0
	_explode_apart(knock)
	game.on_mech_died(self)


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
		"tank": t.dash_lock = maxf(t.dash_lock, 0.6) # le choc coupe les propulseurs
		"siege": t.burn = maxf(t.burn, 1.5)
		"knight": t.jam_t = maxf(t.jam_t, 0.3)


# ---------------------------------------------------------------- démembrement

func _break(part: String, knock: Vector3) -> void:
	var node_name := part
	if part == "torso":
		node_name = "chest"
	_detach(part, node_name, knock)
	if part != "torso" and is_instance_valid(last_hit_by) and last_hit_by != self:
		game.stat(last_hit_by, "parts")
	game.part_event(self, part)
	match part:
		"arm_r":
			blocking = false
			# Lame secondaire qui jaillit du moignon
			var st := _stump_of("arm_r")
			if st:
				MechModel.blade(st, self, false)
		"reactor":
			pass # la recharge d'énergie est divisée par deux (voir _regen_en)
		"leg_l", "leg_r":
			if legless():
				game.part_event(self, "legless")
		"torso":
			# Torse détruit : le cœur du mecha lâche, il explose
			if not dead:
				var c := global_position + Vector3.UP * 2.0
				game.fx.explosion(c, 6.0, Color(1, 0.85, 0.4))
				game.shake_at(c, 1.4)
				_die(knock + Vector3.UP * 6.0)


## Le propriétaire remonte son bras ramassé au sol (à 40 % de résistance).
func reattach(part: String, node: Node3D) -> void:
	var stump: Node3D = get(part)
	if stump == null or not is_instance_valid(stump) or stump.get_parent() == null:
		node.queue_free()
		return
	stump.get_parent().add_child(node)
	node.transform = stump.transform
	stumps.erase(stump)
	stump.queue_free()
	set(part, node)
	lost.erase(part)
	part_hp[part] = max_hp * MechData.PARTS[part][0] * 0.4
	if part == "arm_l":
		arm_blade = false
	game.fx.burst(node.global_position, Color(1, 0.9, 0.5), 16, 6.0, 0.2, 0.35)
	game.sfx.play("reload", global_position, 4.0)
	game.sfx.play("clack", global_position, 2.0)
	game.part_event(self, "reattach")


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
	_stump_guts(stump, part)
	var gt := node.global_transform
	if part in ["arm_l", "arm_r"]:
		# le bras tombe au sol et reste récupérable quelques secondes
		node.get_parent().remove_child(node)
		var pk := PartPickup.new()
		game.world.add_child(pk)
		var sd := Vector3(game.rng.randf_range(-1, 1), 0, game.rng.randf_range(-1, 1)).normalized()
		var v0: Vector3 = velocity * 0.3 + knock * 0.4 + sd * game.rng.randf_range(3, 6) + Vector3.UP * game.rng.randf_range(8, 11)
		# point de départ tiré de l'état de la simulation, pas de la pose animée
		# (sinon la chute dépend des images affichées et le jeu en ligne se désynchronise)
		var rr := Vector3(cos(yaw), 0, -sin(yaw)) * (-1.0 if part == "arm_l" else 1.0)
		var origin := global_position + Vector3.UP * (1.3 if legless() else 2.0) + rr * 1.0
		pk.setup(game, self, part, node, origin, v0)
		set(node_name, stump)
		game.fx.burst(gt.origin, _leak_color(), 20, 9.0, 0.3, 0.6, true)
		game.fx.burst(gt.origin, Color(1, 0.9, 0.5), 8, 12.0, 0.15, 0.3)
		game.sfx.play("hit_big", gt.origin)
		game.shake_at(gt.origin, 0.6)
		return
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
	game.fx.burst(p, _leak_color(), 20, 9.0, 0.3, 0.6, true)
	game.fx.burst(p, Color(1, 0.9, 0.5), 8, 12.0, 0.15, 0.3)
	game.sfx.play("hit_big", p)
	game.shake_at(p, 0.6)


func _explode_apart(knock: Vector3) -> void:
	for part in ["head", "arm_r", "arm_l", "reactor", "leg_l", "leg_r"]:
		# hasard de la simulation : les bras tombés au sol en dépendent (jeu en ligne)
		_detach(part, part, knock + Vector3(game.rng.randf_range(-6, 6), game.rng.randf_range(2, 8), game.rng.randf_range(-6, 6)))
	_detach("core", "torso", knock)
	knee_l = leg_l
	knee_r = leg_r
	var c := global_position + Vector3.UP * 1.5
	game.fx.explosion(c, 4.0, data.glow)
	game.fx.explosion(c + Vector3.UP, 3.0, Color(1, 0.5, 0.15))
	game.sfx.play("boom", c)


func _leak_color() -> Color:
	match id:
		"bio": return Color(0.12, 0.1, 0.09)
		"elec": return Color(0.4, 0.95, 1.0)
		"mil", "tank", "siege": return Color(0.25, 0.22, 0.2) # huile noire
		"knight": return Color(0.85, 0.9, 1.0) # liquide de refroidissement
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
			_:
				if randf() < 0.5:
					game.fx.burst(p, _leak_color(), 1, 2.0, 0.2, 0.5, false)
				if randf() < 0.25:
					game.fx.burst(p, Color(1, 0.85, 0.4), 2, 6.0, 0.08, 0.15)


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
		input.parry_held = false
		input.heavy_held = false
		input.heavy_pressed = false
		input.secondary_pressed = false

	_timers(delta)
	_update_yaw(delta)
	var on_floor := is_on_floor()
	if on_floor:
		coyote = COYOTE
		air_jumps = 1
		wall_jumps = 2
		wallrun_t = 0.0
	if input.jump_pressed:
		jump_buffer = BUFFER
	if MELEE_WEAPON.has(cls) and not lost.has("arm_r"):
		# arme de corps à corps : chaque appui sur la gâchette = un coup
		# (rester appuyé ne frappe pas en boucle ; 3 appuis = combo)
		if input.shoot_held and not trig_prev:
			input.melee_pressed = true
		trig_prev = input.shoot_held
		input.shoot_held = false
	# mecha à distance : il garde ses coups (X et coup lourd), mais ils font
	# moitié moins mal que ceux d'une vraie arme de mêlée (RANGED_MELEE)
	if input.melee_pressed:
		melee_buf = 0.2
	if input.heavy_pressed:
		heavy_buf = 0.2
	blocking = false # le Blade frappe avec son espadon : plus de bouclier

	# Dégagement : seule une parade casse l'étourdissement d'un coup normal
	if stun_t > 0.0 and not hard_stun and not dead and game.fighting and state_t > 0.0:
		if input.parry_pressed and parry_cd <= 0.0 and spend(MechData.ENERGY.parry):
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
			"heavy": _st_heavy(delta, on_floor)
			"throw": _st_throw(delta, on_floor)
			"dashstrike": _st_dashstrike(delta)
			"ram": _st_ram(delta)
			"execute": _st_execute(delta)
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
	# Tremplins de l'arène : propulsion vers les tours et le Creuset
	if pad_cd <= 0.0 and not dead and game.arena and global_position.y < 1.0:
		for pd in game.arena.pads:
			var off: Vector3 = global_position - pd[0]
			off.y = 0
			if off.length() < pd[1]:
				var l: Vector3 = pd[2]
				velocity = Vector3(l.x + velocity.x * 0.3, l.y * (0.8 if legless() else 1.0), l.z + velocity.z * 0.3)
				pad_cd = 0.8
				air_jumps = 1
				if state in ["slide", "dash"]:
					_set_state("move")
				game.fx.ring(pd[0] + Vector3.UP * 0.2, 3.5, Color(0.4, 1.0, 0.5), 0.3)
				game.fx.burst(pd[0] + Vector3.UP * 0.3, Color(0.5, 1.0, 0.6), 14, 9.0, 0.2, 0.35)
				game.sfx.play("jump", global_position, 4.0)
				game.sfx.play("dash", global_position, 0.0)
				break
	if now_floor:
		pass
	if game.arena.void_fall and global_position.y < -10.0 and not dead:
		# chute dans le vide : mecha détruit (le dernier à l'avoir frappé l'emporte)
		game.part_event(self, "fall")
		hp = 0.0
		_die(Vector3.ZERO)
	elif global_position.y < -25.0 and not game.arena.void_fall:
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
	sec_cd = maxf(0.0, sec_cd - delta)
	guarding = state == "parry" and state_t > PARRY_PERFECT
	if held_by and (not is_instance_valid(held_by) or held_by.state != "throw"):
		held_by = null
	special_cd = maxf(0.0, special_cd - delta * (0.6 if lost.has("reactor") else 1.0))
	dash_lock = maxf(0.0, dash_lock - delta)
	jam_t = maxf(0.0, jam_t - delta)
	frenzy_t = maxf(0.0, frenzy_t - delta)
	berserk_t = maxf(0.0, berserk_t - delta)
	cloak_t = maxf(0.0, cloak_t - delta)
	blind_t = maxf(0.0, blind_t - delta)
	wall_t = maxf(0.0, wall_t - delta)
	if not input.shoot_held:
		spin = maxf(0.0, spin - delta * 1.5)
		if cls == "lancer" and wcharge > 0.0:
			wcharge = maxf(0.0, wcharge - delta * 2.0)
	_new_abilities(delta)
	counter_t = maxf(0.0, counter_t - delta)
	pad_cd = maxf(0.0, pad_cd - delta)
	fortress_t = maxf(0.0, fortress_t - delta)
	overdrive_t = maxf(0.0, overdrive_t - delta)
	if counter_t > 0.0 and game.rng.randf() < 0.4:
		game.fx.burst(hurt_center() + facing() * 0.9, data.glow, 1, 3.0, 0.18, 0.2)
	if fortress_t > 0.0 and game.rng.randf() < 0.3:
		game.fx.burst(global_position + Vector3.UP * randf_range(0.5, 2.8), data.glow, 1, 1.5, 0.2, 0.3)
	if barrage_t >= 0.0:
		barrage_t -= delta
		if barrage_t < 0.0:
			_fire_barrage()
	# TIR réappuyé pendant le rechargement = tentative de rechargement parfait,
	# comme RECHARGER (R2, R2 : la barre apparaît, on réappuie au bon moment)
	var shoot_tap: bool = input.shoot_held and not shoot_prev
	shoot_prev = input.shoot_held
	if shoot_lock and not input.shoot_held:
		shoot_lock = false
	# Rechargement manuel (chargeur pas plein, bras armé encore là)
	if input.reload_pressed and reload_t <= 0.0 and ammo < data.mag and not lost.has("arm_r"):
		ammo = 0
		reload_t = data.reload
		reload_tried = false
		hot_mag = false
		game.sfx.play("clack", global_position)
	elif (input.reload_pressed or shoot_tap) and reload_t > 0.0 and not reload_tried and jam_t <= 0.0:
		reload_tried = true
		if shoot_tap:
			shoot_lock = true # ce R2 sert à recharger, pas à tirer
		if reload_progress() >= RELOAD_WIN.x and reload_progress() <= RELOAD_WIN.y:
			# rechargement parfait : instantané et chargeur renforcé
			reload_t = 0.0
			ammo = data.mag
			hot_mag = true
			reload_fb = 1.0
			game.sfx.play("reload", global_position, 4.0)
			game.sfx.play("guard", global_position, -2.0)
			game.fx.burst(muzzle(), Color(1, 0.9, 0.5), 10, 5.0, 0.18, 0.25)
		else:
			# raté : la culasse s'enraye
			reload_t += 0.7
			reload_fb = -1.0
			game.sfx.play("clack", global_position, 2.0)
			game.sfx.play("stagger", global_position, -8.0)
	reload_fb = move_toward(reload_fb, 0.0, delta * 1.5)
	if reload_t > 0.0 and jam_t <= 0.0:
		reload_t -= delta * (1.4 if legless() else 1.0)
		if reload_t <= 0.0:
			ammo = data.mag
			reload_tried = false
			hot_mag = false
			if game:
				game.sfx.play("reload", global_position)
	coyote -= delta
	if liftoff_t > 0.0:
		liftoff_t -= delta
		velocity.y += liftoff_acc * delta
		# flammes des réacteurs sous les pieds pendant la poussée
		for lg in [leg_l, leg_r]:
			if lg and is_instance_valid(lg) and lg.visible:
				var fp: Vector3 = lg.global_position + Vector3.DOWN * 1.5
				game.fx.burst(fp, Color(1.0, 0.7, 0.3), 2, 4.0, 0.22, 0.12)
				game.fx.burst(fp, data.glow, 1, 2.0, 0.3, 0.1)
	jump_buffer -= delta
	melee_buf = maxf(0.0, melee_buf - delta)
	heavy_buf = maxf(0.0, heavy_buf - delta)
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
			if since_hit > 5.0 and hp < max_hp:
				hp = minf(max_hp, hp + data.regen * delta)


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
		accel *= 2.4 # freinage franc : le mecha plante ses pieds au lieu de glisser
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
	# Course sur les murs
	var hspd := Vector3(velocity.x, 0, velocity.z).length()
	var can_run := not on_floor and is_on_wall_only() and legs == 0 and wallrun_t < 1.6 and velocity.y < 9.0
	if can_run and (wallrun or hspd > 9.0) and overheat <= 0.0:
		if not wallrun:
			game.sfx.play("land", global_position, -4.0)
			game.fx.burst(global_position + Vector3.UP, Color(0.6, 0.57, 0.52), 8, 4.0, 0.3, 0.4, false)
		wallrun = true
		wallrun_t += delta
		var n := wall_normal
		n.y = 0
		n = n.normalized()
		var along := Vector3(velocity.x, 0, velocity.z) - n * Vector3(velocity.x, 0, velocity.z).dot(n)
		if along.length() < 0.5:
			along = facing() - n * facing().dot(n)
		along = along.normalized()
		# vitesse maintenue le long du mur, petite descente, plaqué contre lui
		var run_spd := maxf(hspd, data.speed * 1.5)
		var hv := along * run_spd - n * 2.0
		velocity.x = hv.x
		velocity.z = hv.z
		velocity.y = move_toward(velocity.y, -1.0 - wallrun_t * 2.0, 40.0 * delta)
		wallrun_side = signf(n.dot(facing().cross(Vector3.UP)))
		wall_jumps = maxi(wall_jumps, 1)
		air_jumps = maxi(air_jumps, 1)
		if game.rng.randf() < 0.7:
			game.fx.burst(global_position + Vector3.UP * 0.6 - n * 0.8, Color(1, 0.75, 0.35), 1, 5.0, 0.12, 0.2)
		if game.rng.randf() < 0.1:
			game.sfx.play("slide", global_position, -10.0)
	else:
		wallrun = false
	# Propulseurs dorsaux : maintenir saut en l'air (après les sauts) pour planer
	boosting = false
	if not on_floor and input.jump_held and air_jumps == 0 and jump_buffer <= 0.0 and velocity.y < 2.0 and overheat <= 0.0:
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
			var keep_h := Vector3(velocity.x, 0, velocity.z) * (0.85 if wallrun else 0.0)
			velocity = n.normalized() * 13.0 + wish * 4.0 + keep_h
			velocity.y = data.jump * 1.05
			wallrun = false
			game.sfx.play("dash", global_position, -4.0)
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
	# Corps à corps : léger, lourd (maintenir = chargé), léger + lourd = projection
	# Un appui fait juste avant la fin d'une action n'est pas perdu.
	if melee_cd <= 0.0 and not input.melee_pressed and not input.heavy_pressed:
		if melee_buf > 0.0:
			input.melee_pressed = true
		elif heavy_buf > 0.0:
			input.heavy_pressed = true
	if (input.melee_pressed or input.heavy_pressed) and melee_cd <= 0.0:
		if input.melee_pressed and (input.heavy_pressed or input.heavy_held) and on_floor:
			_start_throw()
		elif input.heavy_pressed and not on_floor and _height_above_ground() > 2.2:
			_set_state("slam")
			velocity = aim_flat() * 6.0 + Vector3.DOWN * 46.0
			game.sfx.play("swing", global_position)
		elif input.heavy_pressed and _can_execute():
			_start_execute()
		elif input.heavy_pressed:
			_start_heavy()
		else:
			combo = 0
			_start_melee("normal")
		return
	if input.secondary_pressed and held_part != "":
		# lancer le bras ennemi ramassé
		var src := global_position + Vector3.UP * 2.6 + facing() * 0.6
		_spawn("scrap", src, aim_dir() * 42.0 + Vector3.UP * 4.0, 45.0)
		held_part = ""
		game.sfx.play("swing", src, 4.0)
		game.sfx.play("launch", src, -6.0)
		input.secondary_pressed = false
	if input.secondary_pressed and sec_cd <= 0.0 and jam_t <= 0.0:
		if _secondary():
			return
	# Lame secondaire : le bouton de tir frappe quand le bras armé est perdu
	if (lost.has("arm_r") or MELEE_WEAPON.has(cls)) and input.shoot_held and shot_cd <= 0.0:
		shot_cd = float(MELEE_WEAPON[cls][0]) if MELEE_WEAPON.has(cls) and not lost.has("arm_r") else 0.45
		combo = 0
		_start_melee("stab")
		return
	if input.special_pressed and special_cd <= 0.0 and overheat <= 0.0 and jam_t <= 0.0:
		if spend(MechData.ENERGY.special):
			_special()


func _jump(mult: float) -> void:
	# Décollage : départ un peu plus lent, puis les réacteurs poussent pendant
	# 0,15 s (même hauteur au final, mais on sent la machine s'arracher du sol)
	velocity.y = data.jump * mult * 0.72
	liftoff_t = 0.15
	liftoff_acc = data.jump * mult * 0.28 / 0.15
	coyote = 0.0
	jump_buffer = 0.0
	squash = maxf(squash, 0.55) # le châssis s'écrase avant de partir
	game.sfx.play("jump", global_position, 2.0)
	if is_on_floor():
		var g0 := global_position + Vector3.UP * 0.1
		game.fx.ring(g0, 3.2, Color(0.6, 0.56, 0.5), 0.3)
		game.fx.burst(g0, Color(0.55, 0.52, 0.48), 14, 7.0, 0.35, 0.45, false)
		game.shake_at(global_position, 0.12 * mass)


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
	var spd := h.length()
	var wish := wish_dir()
	slide_dir = slide_dir.slerp(wish, 2.5 * delta).normalized() if wish.length() > 0.2 else slide_dir
	# en descente, la pente accélère la glissade (et l'entretient) ; à plat elle s'use
	var down := Vector3(floor_normal.x, 0, floor_normal.z)
	var downhill := 0.0
	if on_floor and down.length() > 0.12:
		downhill = slide_dir.dot(down.normalized()) * down.length()
	if downhill > 0.05:
		spd = minf(spd + GRAVITY * 1.6 * downhill * delta, data.speed * speed_mult() * 2.6)
	else:
		spd = move_toward(spd, data.speed * 0.9 * speed_mult(), 14.0 * delta)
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
	if downhill > 0.05 and input.slide_held:
		pass # on glisse tant que la pente descend et qu'on maintient
	elif state_t > SLIDE_TIME and not input.slide_held:
		_set_state("move")
	elif state_t > SLIDE_TIME * 1.8:
		_set_state("move")


func _st_parry(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	# riposte directe depuis la garde
	if state_t > 0.1 and (input.melee_pressed or input.heavy_pressed) and melee_cd <= 0.0 and can_act():
		parry_cd = MechData.COMBAT.parry_release_cd
		if input.heavy_pressed:
			_start_heavy()
		else:
			_start_melee("normal")
		return
	if guarding and input.parry_held and can_act():
		# Parade maintenue : on avance lentement et l'énergie se vide
		var v: Vector3 = wish_dir() * data.speed * 0.3
		var h := Vector3(velocity.x, 0, velocity.z).move_toward(v, 40.0 * delta)
		velocity.x = h.x
		velocity.z = h.z
		en_delay = maxf(en_delay, 0.15)
		heat += 11.0 * delta
		if heat >= 100.0:
			# surchauffe : la parade cède
			_add_heat(1.0)
			parry_cd = MechData.COMBAT.parry_release_cd
			game.sfx.play("guard", global_position)
			_set_state("move")
			return
	else:
		_friction(delta, 14.0 if on_floor else 2.0)
	if state_t >= PARRY_TIME and not input.parry_held:
		# On lâche : la recharge démarre
		parry_cd = MechData.COMBAT.parry_release_cd
		_set_state("move")


func _start_melee(kind: String) -> void:
	melee_kind = kind
	# Bras de mêlée arraché : coup de pied (sauf bras-lame organique)
	if kind == "normal" and lost.has("arm_l") and not arm_blade:
		melee_kind = "kick" if legs_lost() < 2 else "stab"
	_set_state("melee")
	melee_hit = false
	combo_queued = false
	melee_buf = 0.0
	heavy_buf = 0.0
	# reflet sur l'arme au moment où elle se lève : le coup se lit avant de tomber
	if game:
		game.fx.flash(global_position + Vector3.UP * 3.0 - facing().cross(Vector3.UP) * 1.2, Color(1, 1, 0.9), 0.55)
	var to_t := target.global_position - global_position if is_instance_valid(target) else Vector3.ZERO
	to_t.y = 0
	# Aimantation : si l'adversaire est à peu près devant et à portée d'élan,
	# le coup se tourne vers lui et le mecha fonce dessus.
	var reach: float = data.lunge if melee_kind == "normal" else 6.0
	melee_track = to_t.length() > 0.1 and to_t.normalized().dot(aim_flat()) > 0.35 and dist_to_target() < reach + 2.0 and is_instance_valid(target) and target.cloak_t <= 0.0
	lunge = melee_track and dist_to_target() < reach + 2.0
	slash_done = false
	swing_n += 1
	if arm_r.has_meta("grip_melee") and not lost.has("arm_r") and melee_kind in ["normal", "stab"]:
		cut_pat = combo if melee_kind == "normal" else (swing_n + 2) % 3
		if cls == "striker" and melee_kind == "stab":
			cut_pat = 3
		# direction actuelle de la lame, dans le repère du châssis
		var cur: Vector3 = (arm_r.basis * Vector3.DOWN).normalized()
		cut_from = cur.rotated(Vector3.UP, torso.rotation.y)
		cut_t = 0.0
	game.sfx.play("swing", global_position)


## Calque de rendu de tout le mecha (modèle, ombre) : le calque 11 + n n'est
## vu que par la caméra qui suit le joueur n (camouflage du Spectre).
func _set_vis_layer(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = layer
	for c in n.get_children():
		_set_vis_layer(c, layer)


## Plaques de blindage arrachées par un coup : visuel seulement.
func _armor_shards(at: Vector3, dir: Vector3, n: int) -> void:
	if game == null:
		return
	for k in n:
		var v := dir * randf_range(5.0, 10.0) + Vector3(randf_range(-4, 4), randf_range(4, 9), randf_range(-4, 4))
		var sz := Vector3(randf_range(0.25, 0.5), 0.07, randf_range(0.2, 0.45))
		game.fx.casing(at, v, sz, Color(0.32, 0.31, 0.3).lerp(data.color, 0.5), 1.6)


## Secondes avant que le coup en cours ne porte, -1 s'il n'y en a pas.
func time_to_hit() -> float:
	match state:
		"melee":
			var hit_at := 0.2 / float(data.melee_speed)
			if not melee_hit and state_t < hit_at:
				return hit_at - state_t
		"heavy":
			if heavy_strike < 0.0:
				return maxf(0.0, MechData.COMBAT.heavy_windup - state_t) + 0.06
		"dashstrike", "slam", "ram":
			if not melee_hit:
				return 0.1
	return -1.0


func _melee_range() -> float:
	match melee_kind:
		"kick": return 2.6
		"stab": return float(MELEE_WEAPON[cls][2]) if MELEE_WEAPON.has(cls) and not lost.has("arm_r") else 3.0
	var base: float = data.melee_range
	if MELEE_WEAPON.has(cls) and not lost.has("arm_r"):
		base = maxf(base, float(MELEE_WEAPON[cls][2]))
	return base + (0.8 if frenzy_t > 0.0 else 0.0)


func _st_melee(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var d := dist_to_target()
	var rng := _melee_range()
	var ms: float = data.melee_speed
	var dur := (0.52 if combo < 2 else 0.72) / ms
	if melee_kind != "normal":
		dur = 0.4
	if combo == 0 and state_t < MechData.COMBAT.throw_window and input.heavy_pressed and is_on_floor():
		_start_throw()
		return
	var hit_at := 0.2 / ms # armement visible : on lève l'arme avant de l'abattre
	if state_t < hit_at * 0.35:
		# armement : le mecha se ramasse, perd un peu de vitesse
		_friction(delta, 6.0 if on_floor else 1.5)
	elif state_t < hit_at + 0.04 and lunge and d > rng * 0.75 and legs_lost() < 2:
		# élan : le poids du châssis est jeté en avant (accélération, pas un téléport)
		var dir := (target.global_position - global_position)
		dir.y = 0
		var ls := 32.0 * (0.6 if legs_lost() == 1 else 1.0)
		var want := dir.normalized() * ls
		var k := clampf(16.0 * delta / maxf(data.mass, 0.6), 0.0, 1.0)
		velocity.x = lerpf(velocity.x, want.x, k)
		velocity.z = lerpf(velocity.z, want.z, k)
	elif state_t < hit_at + 0.04:
		# pas d'élan : petit pas en avant quand même
		var f := facing() * 6.0
		velocity.x = lerpf(velocity.x, f.x, 10.0 * delta)
		velocity.z = lerpf(velocity.z, f.z, 10.0 * delta)
	else:
		# après le coup : le châssis continue sur sa lancée puis se pose
		_friction(delta, (4.5 if on_floor else 1.5) / maxf(data.mass, 0.6))
	if not melee_hit and state_t >= hit_at:
		melee_hit = true
		_melee_check(d, rng)
	if input.melee_pressed and state_t > 0.08 and melee_kind == "normal":
		combo_queued = true
	if input.dash_pressed and can_dash() and state_t > 0.12 and spend(dash_cost()):
		_start_dash(wish_dir())
		return
	# Une fois le coup parti, on n'est plus prisonnier de l'animation :
	# parade, coup lourd ou saut l'interrompent.
	if state_t >= hit_at + 0.03:
		if input.parry_pressed and parry_cd <= 0.0 and spend(MechData.ENERGY.parry):
			combo = 0
			_set_state("parry")
			return
		if input.heavy_pressed and melee_kind == "normal":
			combo = 0
			_start_heavy()
			return
		if input.jump_pressed and on_floor and legs_lost() < 2:
			combo = 0
			jump_buffer = BUFFER
			_set_state("move")
			return
	if state_t >= dur * (0.62 if combo_queued else 1.0):
		if combo_queued:
			# combo sans fin : 1, 2, 3, 1, 2, 3... seule une parade l'arrête
			combo = (combo + 1) % 3
			_start_melee("normal")
		else:
			if combo >= 2:
				melee_cd = 0.45 # récupération après le coup final
			combo = 0
			_set_state("move")


func _melee_check(d: float, rng: float) -> void:
	if not is_instance_valid(target) or d > rng + 1.3:
		return
	var to := (target.global_position - global_position)
	to.y = 0
	# balayage large : tout ce qui est devant et sur les côtés est pris
	if to.length() > 0.1 and to.normalized().dot(facing()) < -0.2:
		return
	var dmg: float = data.melee_dmg[combo]
	var finisher := combo == 2 and melee_kind == "normal"
	match melee_kind:
		"kick": dmg = data.melee_dmg[0] * 0.45
		"stab": dmg = float(MELEE_WEAPON[cls][1]) if MELEE_WEAPON.has(cls) and not lost.has("arm_r") else 40.0
		"normal":
			# l'arme de mêlée fait ses vrais dégâts : coups 1-2 normaux, 3e coup lourd
			if MELEE_WEAPON.has(cls) and not lost.has("arm_r"):
				dmg = float(MELEE_WEAPON[cls][1]) * [0.85, 0.85, 1.35][combo]
	if frenzy_t > 0.0:
		dmg *= 1.6
	if riposte_t > 0.0:
		dmg *= 1.6 # riposte après une parade parfaite
		riposte_t = 0.0
	dmg *= power_mult()
	if not MELEE_WEAPON.has(cls):
		dmg *= RANGED_MELEE
	var knock := to.normalized() * (12.0 if finisher else 9.0) + Vector3.UP * (3.5 if finisher else 2.5)
	var stun := 0.55 if finisher else 0.3
	if cls == "heavy" and finisher:
		knock *= 1.35
	var hit_pos := target.random_hit_point(finisher)
	if target.take_hit(dmg, knock, stun, self, hit_pos, to.normalized()):
		if finisher:
			apply_effect(target, 1.0)
		# impact d'arme lourde : gel long, gros tremblement, choc sourd
		game.hitstop(0.26 if finisher else 0.16)
		game.shake_at(hit_pos, 1.3 if finisher else 0.85)
		game.kick(self, 0.7 if finisher else 0.45)
		game.sfx.play("boom", hit_pos, -4.0 if finisher else -10.0)
		game.sfx.play("clack", hit_pos, 4.0)
		# gerbe d'étincelles dans le sens du coup, poussière sous la victime
		var sweep := facing().cross(Vector3.UP).normalized() * (1.0 if combo == 1 else -1.0)
		for k in 3:
			game.fx.streak(hit_pos, (sweep + facing() * 0.4 + Vector3(0, 0.3 - k * 0.3, 0)).normalized(), 3.5, Color(1, 0.85, 0.45), 0.18, 0.12)
		game.fx.burst(hit_pos, Color(1, 0.8, 0.4), 18, 14.0, 0.14, 0.3)
		game.fx.burst(target.global_position + Vector3.UP * 0.2, Color(0.55, 0.52, 0.48), 10, 6.0, 0.4, 0.5, false)
		# le coup traverse : l'attaquant est freiné net au contact
		velocity.x *= 0.35
		velocity.z *= 0.35
		game.punch_at(hit_pos, to.normalized() + Vector3.UP * 0.2, 0.9 if finisher else 0.5)
		hit_jerk = maxf(hit_jerk, 0.45 if finisher else 0.3) # les articulations de l'attaquant encaissent aussi
		_armor_shards(hit_pos, to.normalized(), 4 if finisher else 2)
		game.fx.impact(hit_pos, to, data.glow, finisher)
		game.fx.flash(hit_pos, data.glow, 1.3 if finisher else 0.9)
		if finisher:
			game.fx.ring(hit_pos, 2.5, data.glow, 0.25)
			game.sfx.play("boom", hit_pos, -6.0)
		game.fx.burst(hit_pos, data.glow, 8 if finisher else 4, 9.0, 0.3, 0.35)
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


# ---------------------------------------------------------------- phase 1 : lourd, chargé, projection

func _target_in_front(max_d: float, cone := 0.3) -> bool:
	if not is_instance_valid(target) or target.dead:
		return false
	var to := target.global_position - global_position
	if absf(to.y) > 2.6:
		return false
	to.y = 0
	return to.length() <= max_d and (to.length() < 0.1 or to.normalized().dot(facing()) > cone)


## Exécution : un ennemi sans jambes, à portée, peut être achevé d'un coup lourd.
var exec_target: Mech = null
var exec_hits := 0


func _can_execute() -> bool:
	if not is_instance_valid(target) or target.dead or not target.legless():
		return false
	var to := target.global_position - global_position
	to.y = 0
	return to.length() < 4.5


func _start_execute() -> void:
	game.stat(self, "execs")
	exec_target = target
	exec_hits = 0
	_set_state("execute")
	velocity = Vector3.ZERO
	invuln = maxf(invuln, 1.4)
	var to := exec_target.global_position - global_position
	yaw = atan2(-to.x, -to.z) + PI
	exec_target.stun_t = maxf(exec_target.stun_t, 1.6)
	exec_target.hard_stun = true
	exec_target.velocity = Vector3.ZERO
	game.part_event(self, "execute")
	game.sfx.play("charge", global_position, 4.0)
	game.hitstop(0.12)


func _st_execute(delta: float) -> void:
	velocity = Vector3.ZERO
	if not is_instance_valid(exec_target) or exec_target.dead:
		_set_state("move")
		return
	exec_target.stun_t = maxf(exec_target.stun_t, 0.3)
	exec_target.velocity = Vector3.ZERO
	var at := exec_target.hurt_center()
	var steps := [0.35, 0.7]
	if exec_hits < 2 and state_t >= steps[exec_hits]:
		exec_hits += 1
		exec_target.hp = maxf(1.0, exec_target.hp - exec_target.max_hp * 0.08)
		exec_target.flash = 1.0
		exec_target.hit_jerk = 1.0
		game.fx.burst(at, Color(1, 0.9, 0.5), 18, 12.0, 0.2, 0.3)
		game.fx.burst(at, exec_target._leak_color(), 14, 8.0, 0.3, 0.5)
		game.sfx.play("hit_big", at, 3.0)
		game.hitstop(0.1)
		game.shake_at(at, 0.7)
	elif state_t >= 1.05:
		# coup de grâce : le torse cède, le mecha explose
		var dir := (exec_target.global_position - global_position)
		dir.y = 0
		game.hitstop(0.3)
		game.fx.flash(at, Color(1, 0.9, 0.6), 1.8)
		game.sfx.play("hit_big", at, 6.0)
		exec_target.part_hp["torso"] = 0.0
		exec_target._break("torso", dir.normalized() * 14.0)
		exec_target = null
		melee_cd = 0.6
		_set_state("move")


func _start_heavy() -> void:
	_set_state("heavy")
	melee_buf = 0.0
	heavy_buf = 0.0
	# coup lourd annoncé : lueur rouge et grondement pendant l'armement
	if game:
		game.fx.flash(global_position + Vector3.UP * 3.2 - facing().cross(Vector3.UP) * 1.3, Color(1, 0.25, 0.08), 1.1)
		game.fx.ring(global_position + Vector3.UP * 0.3, 2.4, Color(1, 0.3, 0.1), 0.3)
		game.sfx.play("charge", global_position, -8.0)
	melee_kind = "heavy"
	heavy_charge = 0.0
	heavy_charging = false
	heavy_strike = -1.0
	heavy_landed = false
	melee_hit = false
	combo = 0
	game.sfx.play("clack", global_position, -4.0)


func _st_heavy(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var C: Dictionary = MechData.COMBAT
	if heavy_strike < 0.0:
		# Armement (visible) : on peut encore annuler par un dash (feinte)
		_friction(delta, 12.0 if on_floor else 2.0)
		if state_t < C.throw_window and input.melee_pressed and on_floor:
			_start_throw()
			return
		if input.dash_pressed and can_dash() and spend(dash_cost()):
			_start_dash(wish_dir())
			return
		if not heavy_charging and state_t >= C.charge_start and input.heavy_held:
			if spend(MechData.ENERGY.charge):
				heavy_charging = true
				game.sfx.play("charge", global_position, -2.0)
				game.fx.ring(global_position + Vector3.UP * 1.5, 2.2, data.glow, 0.25)
		if heavy_charging:
			heavy_charge = clampf((state_t - C.charge_start) / (C.charge_full - C.charge_start), 0.0, 1.0)
			if randf() < 0.5:
				game.fx.burst(global_position + Vector3.UP * 1.8 - facing() * 0.3, data.glow, 1, 3.0 + heavy_charge * 5.0, 0.2, 0.25)
		var release: bool = not input.heavy_held or state_t >= C.charge_full or (state_t >= C.charge_start and not heavy_charging)
		if release and state_t >= C.heavy_windup:
			heavy_strike = state_t
			lunge = _target_in_front(data.lunge * 0.9, 0.7) and target.cloak_t <= 0.0
			game.sfx.play("swing", global_position, 2.0)
		return
	var st := state_t - heavy_strike
	var d := dist_to_target()
	if st < 0.14 and lunge and d > _melee_range() * 0.7 and legs_lost() < 2:
		var dir := target.global_position - global_position
		dir.y = 0
		var ls := (24.0 + heavy_charge * 10.0) * (0.6 if legs_lost() == 1 else 1.0)
		velocity.x = dir.normalized().x * ls
		velocity.z = dir.normalized().z * ls
	else:
		_friction(delta, 10.0 if on_floor else 2.0)
	if not melee_hit and st >= 0.06:
		melee_hit = true
		_heavy_check(d)
	if heavy_landed and st >= 0.18:
		if input.dash_pressed and can_dash() and spend(dash_cost()):
			melee_cd = 0.15
			_start_dash(wish_dir())
			return
		if input.parry_pressed and parry_cd <= 0.0 and spend(MechData.ENERGY.parry):
			melee_cd = 0.15
			_set_state("parry")
			return
	if st >= 0.06 + (C.heavy_recover if heavy_landed else C.heavy_whiff):
		melee_cd = 0.15
		_set_state("move")


func _heavy_check(d: float) -> void:
	var rng := _melee_range() + 0.4 + heavy_charge * 0.6
	if not is_instance_valid(target) or d > rng + 0.8:
		return
	var to := target.global_position - global_position
	to.y = 0
	if to.length() > 0.1 and to.normalized().dot(facing()) < 0.25:
		return
	var charged := heavy_charging
	var dmg: float = data.heavy_dmg * (1.0 + heavy_charge * MechData.COMBAT.charge_mult)
	if not MELEE_WEAPON.has(cls):
		dmg *= RANGED_MELEE
	if lost.has("arm_l") and not arm_blade:
		dmg *= 0.6 # coup d'épaule
	if frenzy_t > 0.0:
		dmg *= 1.6
	if riposte_t > 0.0:
		dmg *= 1.6
		riposte_t = 0.0
	dmg *= power_mult()
	var knock := to.normalized() * (20.0 + heavy_charge * 12.0) + Vector3.UP * (10.0 + heavy_charge * 5.0)
	var hit_pos := target.random_hit_point(true)
	if target.take_hit(dmg, knock, 0.7 + heavy_charge * 0.3, self, hit_pos, to.normalized(), "charged" if charged else "heavy"):
		heavy_landed = true
		game.punch_at(hit_pos, to.normalized() + Vector3.UP * 0.35, 1.3 + heavy_charge * 0.6)
		hit_jerk = maxf(hit_jerk, 0.6)
		_armor_shards(hit_pos, to.normalized(), 5 + int(heavy_charge * 4.0))
		apply_effect(target, 1.0)
		game.hitstop(0.2 + heavy_charge * 0.1)
		game.shake_at(hit_pos, 1.1 + heavy_charge * 0.5)
		game.fx.flash(hit_pos, data.glow, 1.2 + heavy_charge * 0.8)
		game.fx.ring(hit_pos, 3.0 + heavy_charge * 2.0, data.glow, 0.3)
		game.fx.burst(hit_pos, data.glow, 20, 11.0, 0.3, 0.4)
		game.fx.burst(hit_pos, Color(1, 1, 0.8), 10, 14.0, 0.15, 0.25)
		game.sfx.play("hit_big", hit_pos, 2.0)
		game.sfx.play("boom", hit_pos, -4.0 + heavy_charge * 4.0)
		if id == "elec":
			game.fx.arc(global_position + Vector3.UP * 1.6, hit_pos, data.glow)
		if id == "therm":
			heat = minf(100.0, heat + 10.0)


func _start_throw() -> void:
	_set_state("throw")
	melee_kind = "throw"
	throw_ok = false
	melee_hit = false
	combo = 0
	game.sfx.play("hook", global_position, -4.0)


## Projection : ignore la parade et la garde. Ratée, elle laisse grand ouvert.
func _st_throw(delta: float, on_floor: bool) -> void:
	_apply_gravity(delta)
	var C: Dictionary = MechData.COMBAT
	if not throw_ok:
		if state_t < 0.1 and is_instance_valid(target):
			var dir := target.global_position - global_position
			dir.y = 0
			if dir.length() > 2.2 and dir.length() < data.throw_range + 1.5:
				velocity.x = dir.normalized().x * 9.0
				velocity.z = dir.normalized().z * 9.0
		else:
			_friction(delta, 12.0 if on_floor else 2.0)
		if not melee_hit and state_t >= 0.1:
			melee_hit = true
			if _target_in_front(data.throw_range, 0.4) and target.invuln <= 0.0 and target.held_by == null:
				throw_ok = true
				state_t = 0.0
				target.grabbed(self)
				game.hitstop(0.08)
				game.sfx.play("clack", global_position, 2.0)
				game.fx.flash(target.hurt_center(), Color(1, 1, 1), 2.0)
		if melee_hit and not throw_ok and state_t >= 0.1 + C.throw_whiff:
			_set_state("move")
		return
	# Prise : on soulève l'adversaire, puis on le projette
	velocity = Vector3.ZERO
	if not is_instance_valid(target) or target.dead:
		_set_state("move")
		return
	var lift := minf(state_t, 0.3) / 0.3
	target.global_position = global_position + facing() * 2.0 + Vector3.UP * lift * 1.6
	target.velocity = Vector3.ZERO
	target.stun_t = maxf(target.stun_t, 0.2)
	target.hard_stun = true
	if state_t >= 0.38:
		var dmg: float = data.throw_dmg * power_mult() * (1.6 if riposte_t > 0.0 else 1.0)
		riposte_t = 0.0
		var knock := facing() * (16.0 if cls == "brawler" else 12.0) + Vector3.UP * (4.0 if cls == "brawler" else 9.0)
		var at := target.random_hit_point(true)
		target.held_by = null
		if target.take_hit(dmg, knock, 0.9, self, at, facing(), "throw"):
			apply_effect(target, 1.0)
			game.hitstop(0.22)
			game.shake_at(at, 1.2)
			game.fx.flash(at, data.glow, 1.6)
			game.fx.ring(target.global_position + Vector3.UP * 0.2, 3.5, data.glow, 0.3)
			game.fx.burst(target.global_position, Color(0.6, 0.5, 0.45), 16, 9.0, 0.4, 0.5, false)
			game.sfx.play("hit_big", at, 3.0)
			game.sfx.play("boom", at)
		melee_cd = 0.25
		_set_state("move")


func grabbed(by: Mech) -> void:
	held_by = by
	state = "move"
	stun_t = maxf(stun_t, 0.6)
	hard_stun = true
	combo = 0
	flame_t = 0.0
	velocity = Vector3.ZERO


# ---------------------------------------------------------------- arme secondaire

## Grappin (Brawler), grenade (Gunner), dash-tranchant (Striker).
func _secondary() -> bool:
	match data.secondary:
		"smoke":
			# fumigène : nuage épais, la visée des ennemis dedans part dans les choux
			var sc := global_position + Vector3.UP * 1.0
			for k in 4:
				game.fx.burst(sc, Color(0.45, 0.45, 0.48), 14, 5.0, 1.4, 2.5, false)
			game.fx.ring(sc, 7.0, Color(0.6, 0.6, 0.65), 0.4)
			game.sfx.play("dash", sc, 0.0)
			for m: Mech in _foes_near(9.0):
				m.blind_t = maxf(m.blind_t, 3.0)
		"chain":
			var mzc := muzzle()
			_spawn("chain", mzc, (aim_point() - mzc).normalized() * 85.0, data.secondary_dmg)
			game.sfx.play("hook", mzc, 2.0)
		"blink":
			if not spend(MechData.ENERGY.dashstrike):
				return false
			var bd := aim_flat()
			var dest := global_position + bd * 10.0
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, dest + Vector3.UP * 1.5, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit:
				dest = hit.position - bd * 1.5 - Vector3.UP * 1.5
			game.fx.burst(global_position + Vector3.UP * 1.5, data.glow, 16, 6.0, 0.25, 0.3)
			global_position = dest
			invuln = maxf(invuln, 0.25)
			game.fx.burst(global_position + Vector3.UP * 1.5, data.glow, 16, 6.0, 0.25, 0.3)
			game.sfx.play("emp", global_position, -2.0)
		"drone":
			var dr := Drone.new()
			game.world.add_child(dr)
			dr.setup(game, self, global_position + Vector3.UP * 3.0)
			game.sfx.play("hook", global_position)
		"magnet":
			# champ magnétique : attire les ennemis proches et les déséquilibre
			var c := global_position + Vector3.UP * 1.2
			# harpons à câble tirés sur les ennemis proches : ils sont ramenés au contact
			game.sfx.play("hook", c, 4.0)
			game.sfx.play("gun30", c, -2.0)
			for m: Mech in _foes_near(12.0):
				var pv := global_position - m.global_position
				pv.y = 0
				if m.take_hit(data.secondary_dmg if data.secondary_dmg > 0.0 else 12.0, pv.normalized() * clampf(pv.length() * 1.5, 8.0, 26.0) + Vector3.UP * 4.0, 0.45, self):
					var hc := m.hurt_center()
					var me2: WeakRef = weakref(self)
					var prey: WeakRef = weakref(m)
					game.fx.tether(func(): return me2.get_ref().hurt_center() + Vector3.UP * 0.6 if me2.get_ref() and not me2.get_ref().dead else Vector3.INF,
						func(): return prey.get_ref().hurt_center() if prey.get_ref() and not prey.get_ref().dead else Vector3.INF, 0.6)
					game.fx.impact(hc, hc - c, Color(1, 0.7, 0.3))
		"wall":
			wall_t = 3.0
			game.fx.ring(global_position + facing() * 1.5 + Vector3.UP, 2.5, data.glow, 0.3)
			game.sfx.play("guard", global_position, 3.0)
		"repair":
			var heal := max_hp * 0.18
			hp = minf(max_hp, hp + heal)
			for pn in part_hp:
				if not lost.has(pn):
					part_hp[pn] = minf(max_hp * MechData.PARTS[pn][0], part_hp[pn] + max_hp * MechData.PARTS[pn][0] * 0.35)
			game.fx.ring(global_position + Vector3.UP * 0.3, 3.0, data.glow, 0.5)
			game.fx.burst(global_position + Vector3.UP * 1.6, data.glow, 18, 4.0, 0.2, 0.6)
			game.sfx.play("reload", global_position, 2.0)
		"shadow":
			# pas de l'ombre : surgit dans le dos de la cible
			if not is_instance_valid(target) or dist_to_target() > 22.0 or not spend(MechData.ENERGY.dashstrike):
				return false
			var behind := target.global_position - target.facing() * 2.6
			behind.y = target.global_position.y
			game.fx.burst(global_position + Vector3.UP * 1.5, Color(0.1, 0.1, 0.1), 16, 5.0, 0.3, 0.35, false)
			global_position = behind
			yaw = atan2(-(target.global_position - behind).x, -(target.global_position - behind).z) + PI
			invuln = maxf(invuln, 0.3)
			game.fx.burst(global_position + Vector3.UP * 1.5, data.glow, 12, 5.0, 0.2, 0.3)
			game.sfx.play("dash", global_position, 2.0)
		"leap":
			if not is_on_floor() or not spend(MechData.ENERGY.dashstrike):
				return false
			var goal := target.global_position if is_instance_valid(target) else global_position + facing() * 12.0
			var flat := goal - global_position
			flat.y = 0
			var t := 0.9
			velocity = flat.limit_length(22.0) / t + Vector3.UP * 16.0
			leap_on = true
			game.fx.burst(global_position, Color(0.5, 0.48, 0.45), 14, 6.0, 0.4, 0.5, false)
			game.sfx.play("jump", global_position, 4.0)
		"grapple":
			if lost.has("arm_r"):
				return false
			var mz := muzzle()
			_spawn("hook", mz, (aim_point() - mz).normalized() * 80.0, data.secondary_dmg)
			game.sfx.play("hook", mz, 2.0)
		"grenade":
			if lost.has("arm_l"):
				return false
			var src := global_position + Vector3.UP * 2.6 + facing() * 0.6
			var v := aim_dir() * 23.0 + Vector3.UP * 7.0
			_spawn("grenade", src, v, data.secondary_dmg)
			game.sfx.play("launch", src, -2.0)
			game.sfx.play("swing", src)
		"dashstrike":
			if not spend(MechData.ENERGY.dashstrike):
				return false
			ds_dir = aim_flat()
			if locked and is_instance_valid(target):
				ds_dir = to_target_flat()
			ds_hit = false
			invuln = maxf(invuln, 0.28)
			_set_state("dashstrike")
			game.fx.burst(global_position + Vector3.UP * 1.2, data.glow, 14, 8.0, 0.25, 0.3)
			game.sfx.play("dash", global_position, 3.0)
			game.sfx.play("swing", global_position)
		"counter":
			# Posture de contre : le prochain coup de face est paré parfaitement
			counter_t = 0.8
			shout("CONTRE", 0.8)
			game.fx.ring(hurt_center() + facing() * 0.6, 2.0, data.glow, 0.25)
			game.sfx.play("guard", global_position, 2.0)
		"ram":
			if not spend(MechData.ENERGY.dashstrike):
				return false
			ram_dir = to_target_flat() if (locked and is_instance_valid(target)) else aim_flat()
			ram_hit = false
			_set_state("ram")
			shout("CHARGE D'EPAULE !", 1.0)
			game.sfx.play("dash", global_position, 4.0)
			game.shake_at(global_position, 0.3)
		"mine":
			var mp := global_position + Vector3.UP * 0.6 - facing() * 0.4
			_spawn("mine", mp, -facing() * 3.0 + Vector3.UP * 4.0, data.secondary_dmg)
			shout("MINE POSEE", 0.8)
			game.sfx.play("clack", mp, 2.0)
		"rail":
			if lost.has("arm_r"):
				return false
			var rz := muzzle()
			var ap := aim_point()
			_spawn("rail", rz, (ap - rz).normalized() * 240.0, data.secondary_dmg * power_mult())
			game.sfx.play("gun70", rz, 4.0)
			game.fx.muzzle_blast(rz, (ap - rz), 8.0)
			game.sfx.play("gun70", rz, 0.0)
			game.fx.beam(rz, rz + (ap - rz).normalized() * minf(rz.distance_to(ap), 90.0), data.glow, 0.45, 0.4)
			game.fx.flash(rz, data.glow, 1.4)
			shout("TIR PERFORANT", 0.8)
			velocity -= aim_flat() * 10.0
			game.kick(self, 0.9)
		_:
			return false
	sec_cd = data.secondary_cd
	return true


## Barrage d'artillerie : 8 obus répartis sur la zone marquée.
func _fire_barrage() -> void:
	for i in 8:
		var a: float = i * TAU / 8.0 + game.rng.randf_range(-0.3, 0.3)
		var r: float = game.rng.randf_range(0.5, 5.0)
		var goal := barrage_at + Vector3(cos(a) * r, 0, sin(a) * r)
		var src := goal + Vector3(game.rng.randf_range(-3, 3), 28.0 + i * 2.5, game.rng.randf_range(-3, 3))
		_spawn("mortar", src, (goal - src).normalized() * 30.0, data.shot_dmg * 1.1)
	game.sfx.play("launch", global_position, 2.0)


## Charge d'épaule : le Heavy fonce, percute, et l'adversaire part loin.
func _st_ram(delta: float) -> void:
	_apply_gravity(delta)
	var sp := 31.0 * (0.6 if legs_lost() == 1 else 1.0)
	velocity.x = ram_dir.x * sp
	velocity.z = ram_dir.z * sp
	if randf() < 0.8:
		game.fx.burst(global_position + Vector3.UP * 0.2, Color(0.45, 0.4, 0.35), 1, 2.0, 0.35, 0.4, false)
	if not ram_hit and is_instance_valid(target) and not target.dead:
		var to := target.global_position - global_position
		if absf(to.y) < 2.6:
			to.y = 0
			if to.length() < 2.6 and (to.length() < 0.1 or to.normalized().dot(ram_dir) > 0.2):
				ram_hit = true
				var at := target.hurt_center()
				if target.take_hit(data.secondary_dmg * power_mult(), ram_dir * 22.0 + Vector3.UP * 8.0, 0.8, self, at, ram_dir, "heavy"):
					apply_effect(target, 1.0)
					game.hitstop(0.16)
					game.shake_at(at, 1.1)
					game.fx.flash(at, data.glow, 1.4)
					game.fx.ring(at, 3.0, Color(1, 0.8, 0.5), 0.25)
					game.sfx.play("hit_big", at)
					game.sfx.play("boom", at, -6.0)
					game.kick(self, 0.7)
				velocity.x *= 0.15
				velocity.z *= 0.15
				_set_state("move")
				return
	if state_t >= 0.5 or is_on_wall():
		_set_state("move")


## Dash-tranchant : traverse l'adversaire en le tranchant au passage.
func _st_dashstrike(_delta: float) -> void:
	velocity = ds_dir * 46.0
	velocity.y = 0.0
	if randf() < 0.8:
		game.fx.stream(global_position + Vector3.UP * randf_range(0.6, 2.2), -ds_dir * 4.0, data.glow, 0.25, 0.2)
	if not ds_hit and is_instance_valid(target) and not target.dead:
		var to := target.global_position - global_position
		if absf(to.y) < 2.6:
			to.y = 0
			if to.length() < 2.2:
				ds_hit = true
				var side := ds_dir.cross(Vector3.UP).normalized()
				if side.dot(to) < 0.0:
					side = -side
				var dmg: float = data.secondary_dmg * power_mult() * (1.0 if not lost.has("arm_l") or arm_blade else 0.5)
				var at := target.hurt_center()
				if target.take_hit(dmg, side * 9.0 + Vector3.UP * 5.0, 0.45, self, at, ds_dir):
					apply_effect(target, 0.8)
					game.hitstop(0.11)
					game.shake_at(at, 0.7)
					game.fx.flash(at, data.glow, 1.4)
					game.fx.arc(at - ds_dir * 3.0, at + ds_dir * 3.0, data.glow)
					game.sfx.play("hit_big", at)
	if state_t >= 0.24:
		velocity = ds_dir * data.speed * speed_mult() * 1.4
		_set_state("move")


# ---------------------------------------------------------------- armes

func _weapons() -> void:
	if MELEE_WEAPON.has(cls) or lost.has("arm_r"):
		return
	if not input.shoot_held or shoot_lock or shot_cd > 0.0 or reload_t > 0.0 or not is_instance_valid(target):
		return
	if id == "therm" and overheat > 0.0:
		return
	if cls == "recon" and get_tree().get_nodes_in_group("drone").filter(func(d): return not d.is_queued_for_deletion()).size() >= 4:
		return
	var mz := muzzle()
	var aim := aim_point()
	if radar_down():
		# Radar perturbé : la visée part dans les choux
		aim += Vector3(game.rng.randf_range(-1.8, 1.8), game.rng.randf_range(-1.2, 1.2), game.rng.randf_range(-1.8, 1.8))
	var dir := (aim - mz).normalized()
	match cls:
		"brawler":
			for i in 6:
				_spawn("pellet", mz, (dir + _spread(0.075)).normalized() * 90.0, data.shot_dmg)
			game.sfx.play("gun_sg", mz, 3.0)
		"gunner":
			dir = (dir + _spread(0.012)).normalized()
			_spawn("slug", mz, dir * 120.0, data.shot_dmg)
			game.sfx.play("gun30", mz, 1.0)
		"striker":
			dir = (dir + _spread(0.01)).normalized()
			_spawn("slug", mz, dir * 125.0, data.shot_dmg)
			game.sfx.play("gun20", mz, 0.0)
		"assault":
			dir = (dir + _spread(0.012)).normalized()
			_spawn("slug", mz, dir * 120.0, data.shot_dmg)
			game.sfx.play("gun30", mz, 0.0)
		"heavy":
			# canon d'avant-bras : obus explosif
			dir = (dir + _spread(0.01)).normalized()
			_spawn("shell", mz, dir * 85.0, data.shot_dmg)
			game.sfx.play("gun70", mz, 3.0)
			game.fx.ring(mz, 2.0, Color(1, 0.8, 0.5), 0.15)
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
		"spectre":
			# fusil à rafale : trois balles d'affilée
			_spawn("slug", mz, (dir + _spread(0.008)).normalized() * 130.0, data.shot_dmg)
			burst_left = 2
			burst_t = 0.07
			game.sfx.play("gun30", mz, -2.0)
		"reaper":
			# mitrailleuse rotative : monte en régime, la dispersion grandit
			spin = minf(1.0, spin + 0.12)
			dir = (dir + _spread(0.02 + spin * 0.03)).normalized()
			_spawn("bullet", mz, dir * 140.0, data.shot_dmg)
			game.sfx.play("gun20", mz, -5.0)
		"lancer":
			# canon à charge : il faut garder la détente, le tir part à pleine charge
			wcharge += 0.25
			if wcharge < 1.0:
				shot_cd = 0.1
				# la culasse se verrouille, l'obus est chambré
				game.fx.burst(mz, Color(0.5, 0.48, 0.45), 1, 1.5, 0.15, 0.3, false)
				if int(wcharge * 4.0) % 2 == 0:
					game.sfx.play("clack", mz, -6.0)
				return
			wcharge = 0.0
			_spawn("rail", mz, dir * 260.0, data.shot_dmg)
			game.sfx.play("gun70", mz, 6.0)
			game.sfx.play("boom", mz, -4.0)
		"hunter":
			for i in 2:
				var side2 := aim_flat().cross(Vector3.UP) * (0.5 if i == 0 else -0.5)
				var v0 := (dir + side2 * 0.6 + Vector3.UP * 0.35).normalized() * 34.0
				_spawn("missile", global_position + Vector3.UP * 3.0 + side2, v0, data.shot_dmg)
			game.sfx.play("launch", mz, 0.0)
		"tesla":
			# fusil à pompe automatique : gerbe de chevrotines lourdes, redoutable de près
			for i in 7:
				_spawn("bullet", mz, (dir + _spread(0.075)).normalized() * 115.0, data.shot_dmg * 0.24)
			game.sfx.play("gun_sg", mz, 2.0)
			game.sfx.play("gun30", mz, -4.0)
		"breacher":
			for i in 5:
				_spawn("flak", mz, (dir + _spread(0.09)).normalized() * 60.0, data.shot_dmg)
			game.sfx.play("gun70", mz, 2.0)
			game.sfx.play("gun_sg", mz, 0.0)
		"warden":
			_spawn("plasma", mz, (dir + _spread(0.01)).normalized() * 62.0, data.shot_dmg)
			game.sfx.play("gun70", mz, 0.0)
			game.sfx.play("launch", mz, -6.0)
		"ronin":
			for i in 3:
				var fan := aim_flat().cross(Vector3.UP) * (i - 1) * 0.08
				_spawn("kunai", mz, (dir + fan).normalized() * 110.0, data.shot_dmg)
			game.sfx.play("swing", mz, 2.0)
		"titan":
			dir = (dir + _spread(0.015)).normalized()
			_spawn("nail", mz, dir * 130.0, data.shot_dmg)
			game.sfx.play("gun30", mz, 0.0)
			game.sfx.play("clack", mz, -2.0)
		"artillery":
			var top := global_position + Vector3.UP * 3.2 - facing() * 0.4
			for i in 3:
				var t0 := 0.85 + Vector2(aim.x - top.x, aim.z - top.z).length() * 0.018 + i * 0.12
				# anticipation : l'obus tombe là où la cible va être
				var lead := Vector3(target.velocity.x, 0, target.velocity.z) * t0 * 0.7 if is_instance_valid(target) else Vector3.ZERO
				var goal := aim + lead + Vector3(game.rng.randf_range(-2.0, 2.0), 0, game.rng.randf_range(-2.0, 2.0))
				goal.y = target.global_position.y + 0.3
				var flat := goal - top
				var dy := flat.y
				flat.y = 0
				var t := 0.85 + flat.length() * 0.016 + i * 0.1
				var v := flat / t
				v.y = (dy + 0.5 * 30.0 * t * t) / t
				_spawn("mortar", top + Vector3(game.rng.randf_range(-0.3, 0.3), 0, 0), v, data.shot_dmg)
			game.sfx.play("launch", top, 1.0)
			game.sfx.play("gun70", top, -6.0)
			mz = top
	shot_cd = data.shot_cd * (0.6 if overdrive_t > 0.0 else 1.0)
	recoil = 1.0
	if id == "therm":
		_add_heat(data.heat)
	# Recul : le mecha est repoussé, la caméra encaisse, gros flash au canon.
	var kick: float = data.recoil
	var back := -aim_flat()
	velocity += back * kick * (0.3 if legless() else 1.0)
	if not is_on_floor():
		velocity.y += kick * 0.35
	# boule de feu en cône, fumée noire qui traîne, poussière au sol
	game.fx.muzzle_blast(mz, aim_dir(), kick, global_position if is_on_floor() else Vector3.INF)
	_muzzle_star(mz, aim_dir(), kick)
	# Grosse douille éjectée sur le côté
	var side := aim_flat().cross(Vector3.UP).normalized()
	if not cls in ["tesla", "warden"]:
		# Grosse douille de 30 à 70 mm éjectée par la fenêtre de culasse, avec un filet de fumée
		var big: float = clampf(kick / 7.0, 0.9, 1.9)
		var port: Vector3 = mz - aim_flat() * (1.0 + 0.15 * big) + Vector3.UP * 0.25
		var col := Color(0.75, 0.15, 0.1) if cls == "brawler" else Color(0.9, 0.66, 0.22)
		game.fx.casing(port, side * randf_range(5.0, 8.0) + Vector3.UP * randf_range(6.0, 9.0) - aim_flat() * randf_range(0.5, 2.0) + velocity * 0.6, Vector3(0.24, 0.24, 0.66) * big, col, 2.2)
		game.fx.smoke(port, side * 2.0 + Vector3.UP * 1.5, Color(0.42, 0.4, 0.38), 0.12 * big, 0.45 * big, 0.7)
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self) and game:
				game.sfx.play("clack", global_position + side * 3.0, -10.0))
	game.kick(self, kick / 9.0)
	game.shake_at(mz, 0.12 + kick * 0.03)
	ammo -= 1
	if ammo <= 0:
		reload_t = data.reload
		reload_tried = false
		hot_mag = false
		game.sfx.play("clack", global_position)


func _spread(s: float) -> Vector3:
	return Vector3(game.rng.randf_range(-1, 1), game.rng.randf_range(-1, 1), game.rng.randf_range(-1, 1)) * s


func _add_heat(v: float) -> void:
	heat += v
	if heat >= 100.0 and overheat <= 0.0:
		heat = 100.0
		overheat = 2.2
		if game:
			var bp := global_position + Vector3.UP * 2.4 - facing() * 0.8
			game.fx.burst(bp, Color(0.85, 0.85, 0.88), 34, 10.0, 0.7, 1.1, false)
			game.fx.burst(bp, Color(1, 0.6, 0.15), 26, 13.0, 0.16, 0.5)
			game.fx.flash(bp, Color(1, 0.35, 0.08), 4.0)
			game.fx.ring(bp, 5.5, Color(1, 0.4, 0.1), 0.35)
			game.fx.shockwave(global_position + Vector3.UP * 0.1, 6.0, Color(1, 0.3, 0.05), 0.45)
			var rpos: Vector3 = reactor.global_position + Vector3.UP * 0.4 if is_instance_valid(reactor) and not lost.has("reactor") else bp
			game.fx.reactor_blast(rpos, -facing(), Color(1, 0.45, 0.12), 1.2)
			# deux jets de vapeur crèvent les évents des épaules
			var side := facing().rotated(Vector3.UP, PI * 0.5)
			for sg in [-1.0, 1.0]:
				var vp: Vector3 = bp + side * 0.9 * sg
				game.fx.streak(vp, Vector3.UP + side * 0.4 * sg - facing() * 0.3, 6.0, Color(0.95, 0.95, 1.0), 0.6, 0.35)
				game.fx.streak(vp, Vector3.UP + side * 0.4 * sg - facing() * 0.3, 4.0, Color(1, 0.5, 0.15), 0.4, 0.18)
			game.shake_at(bp, 0.6)
			game.sfx.play("boom", bp, -4.0)
			game.sfx.play("emp", bp, -6.0)
		flame_t = 0.0
		game.sfx.play("overheat", global_position)
		game.fx.burst(global_position + Vector3.UP * 2.4, Color(1, 0.4, 0.1), 16, 7.0, 0.3, 0.5)
		game.part_event(self, "overheat")


## Surchauffe : le réacteur dorsal sort du dos, rouge incandescent, et fume.
func _overheat_visual(delta: float) -> void:
	if reactor == null or not is_instance_valid(reactor) or lost.has("reactor"):
		return
	# modèle reconstruit (nouvelle manche) : on repart de zéro
	if reactor_core != null and (not is_instance_valid(reactor_core) or reactor_core.get_parent() != reactor):
		reactor_core = null
		reactor_home = Vector3.INF
	elif not is_instance_valid(reactor_core):
		reactor_core = null
	if reactor_home == Vector3.INF:
		reactor_home = reactor.position
	var want := 1.0 if overheat > 0.0 else 0.0
	# sort vite, rentre lentement
	reactor_out = move_toward(reactor_out, want, delta * (6.0 if want > reactor_out else 1.2))
	reactor.position = reactor_home + Vector3(0, 0.25, -0.75) * reactor_out
	reactor.rotation.x = -0.35 * reactor_out
	if reactor_out <= 0.01:
		if is_instance_valid(reactor_core):
			reactor_core.visible = false
		return
	if not is_instance_valid(reactor_core):
		# cœur incandescent : barres rouges qui apparaissent entre le dos et le réacteur
		reactor_core = Node3D.new()
		reactor.add_child(reactor_core)
		var hot := PS1.fx_material(Color(1.0, 0.25, 0.05))
		var white := PS1.fx_material(Color(1.0, 0.85, 0.5))
		# face arrière (côté caméra) : grille rouge incandescente au cœur blanc
		PS1.part(reactor_core, "box", Vector3(1.1, 1.1, 0.14), Vector3(0, 0.25, -0.62), hot)
		PS1.part(reactor_core, "box", Vector3(0.6, 0.6, 0.1), Vector3(0, 0.25, -0.7), white)
		for x in [-0.42, 0.42]:
			PS1.part(reactor_core, "box", Vector3(0.12, 1.3, 0.12), Vector3(x, 0.25, -0.55), hot)
		# liaison avec le dos : barres chauffées à blanc
		for x in [-0.3, 0.0, 0.3]:
			PS1.part(reactor_core, "cyl", Vector3(0.07, 0.8, 0), Vector3(x, 0.25, 0.35), hot, Vector3(90, 0, 0))
		# ailettes de refroidissement déployées, chauffées au rouge
		for i in 4:
			PS1.part(reactor_core, "box", Vector3(1.5, 0.06, 0.4), Vector3(0, -0.25 + i * 0.33, -0.3), hot)
		# lueur rouge qui éclaire le mecha et le sol
		var gl := OmniLight3D.new()
		gl.light_color = Color(1.0, 0.35, 0.08)
		gl.light_energy = 3.0
		gl.omni_range = 7.0
		gl.position = Vector3(0, 0.25, -1.0)
		reactor_core.add_child(gl)
	reactor_core.visible = true
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.025)
	reactor_core.scale = Vector3.ONE * reactor_out * pulse
	var rp := reactor.global_position + Vector3.UP * 0.4
	# fumée épaisse, braises et vapeur
	if randf() < 0.9 * reactor_out:
		game.fx.burst(rp + Vector3(randf_range(-0.4, 0.4), 0.3, randf_range(-0.4, 0.4)), Color(0.3, 0.29, 0.3), 1, 2.5, 0.7, 1.2, false)
	if randf() < 0.5 * reactor_out:
		game.fx.burst(rp, Color(0.8, 0.8, 0.82), 1, 4.0, 0.5, 0.6, false)
	if randf() < 0.55 * reactor_out:
		game.fx.burst(rp, Color(1, 0.5, 0.1), 3, 6.0, 0.12, 0.45)
	# jets de vapeur par à-coups, étincelles et arcs sur le réacteur
	if randf() < 0.12 * reactor_out:
		var up := Vector3(randf_range(-0.3, 0.3), 1.0, randf_range(-0.3, 0.3))
		game.fx.streak(rp, up, 3.5 + randf() * 2.0, Color(0.95, 0.95, 1.0), 0.35, 0.22)
	if randf() < 0.06 * reactor_out:
		game.fx.arc(rp, rp + Vector3(randf_range(-1.6, 1.6), randf_range(-0.6, 1.2), randf_range(-1.6, 1.6)), Color(1, 0.55, 0.2))
	# la carcasse rougeoie et le sol brûle sous les patins
	if randf() < 0.25 * reactor_out and is_on_floor():
		game.fx.burst(global_position + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8)), Color(1, 0.4, 0.1), 1, 1.5, 0.2, 0.5)


func _foes_near(r: float) -> Array:
	var out := []
	for m: Mech in game.mechs:
		if m != self and m.team != team and not m.dead and m.global_position.distance_to(global_position) < r:
			out.append(m)
	return out


## Capacités des 8 nouvelles classes qui durent dans le temps.
func _new_abilities(delta: float) -> void:
	# Spectre : fin de rafale
	if burst_left > 0:
		burst_t -= delta
		if burst_t <= 0.0:
			burst_t = 0.07
			burst_left -= 1
			var bmz := muzzle()
			_spawn("slug", bmz, ((aim_point() - bmz).normalized() + _spread(0.012)).normalized() * 130.0, data.shot_dmg)
			game.sfx.play("gun30", bmz, -4.0)
			game.fx.flash(bmz, Color(1, 0.85, 0.5), 0.6)
	# Spectre camouflé : les ennemis le perdent
	if cloak_t > 0.0:
		for m: Mech in game.mechs:
			if m != self and not m.dead and m.target == self:
				m.blind_t = maxf(m.blind_t, 0.2)
	# Lancer : frappe orbitale
	if orb_t >= 0.0:
		orb_t -= delta
		if orb_t < 0.0:
			# obus de 155 qui tombe du ciel
			game.fx.streak(orb_at + Vector3.UP * 40.0, Vector3.DOWN, 40.0, Color(1, 0.6, 0.2), 0.3, 0.5)
			game.fx.explosion(orb_at, 4.5, Color(1, 0.55, 0.15))
			game.sfx.play("gun70", orb_at, 6.0)
			game.sfx.play("boom", orb_at, 4.0)
			game.shake_at(orb_at, 1.2)
			for m: Mech in game.mechs:
				if m != self and not m.dead and Vector2(m.global_position.x - orb_at.x, m.global_position.z - orb_at.z).length() < 4.5:
					m.take_hit(130.0 * power_mult(), Vector3.UP * 12.0, 0.8, self)
	# Tesla : tempête
	if storm_t > 0.0:
		storm_t -= delta
		storm_tick -= delta
		if storm_tick <= 0.0:
			storm_tick = 0.4
			# mitrailleuses d'épaule automatiques : rafales sur tout ennemi proche
			for m: Mech in _foes_near(9.0):
				var src := global_position + Vector3.UP * 3.0
				var hc := m.hurt_center()
				game.fx.streak(src, (hc - src).normalized(), src.distance_to(hc), Color(1, 0.85, 0.45), 0.08, 0.1)
				game.fx.impact(hc, hc - src, Color(1, 0.7, 0.3))
				m.take_hit(16.0 * power_mult(), Vector3.UP * 1.5, 0.15, self)
			game.sfx.play("gun20", global_position, 0.0)
			var rr := Vector3(cos(yaw), 0, -sin(yaw))
			game.fx.casing(global_position + Vector3.UP * 3.0 + rr * 0.6, rr * 4.0 + Vector3.UP * 5.0, Vector3(0.14, 0.14, 0.38), Color(0.9, 0.66, 0.22), 1.6)
	# Warden : pluie de plasma
	if plasma_rain > 0:
		plasma_t -= delta
		if plasma_t <= 0.0:
			plasma_t = 0.18
			plasma_rain -= 1
			var a: float = game.rng.randf() * TAU
			var r: float = game.rng.randf_range(0.0, 4.5)
			var goal := plasma_at + Vector3(cos(a) * r, 0.2, sin(a) * r)
			_spawn("plasma", goal + Vector3(0, 26.0, 0), Vector3.DOWN * 40.0, 34.0)
	# Titan : atterrissage du saut écrasant, séisme
	if leap_on and is_on_floor() and velocity.y <= 0.1:
		leap_on = false
		_shockwave(6.0, data.secondary_dmg)
	if quake_t >= 0.0:
		quake_t -= delta
		if quake_t < 0.0 and quake_n > 0:
			quake_n -= 1
			_shockwave(5.0 + (3 - quake_n) * 3.0, 35.0)
			quake_t = 0.35 if quake_n > 0 else -1.0


func _shockwave(r: float, dmg: float) -> void:
	var c := global_position + Vector3.UP * 0.2
	game.fx.ring(c, r, data.glow, 0.35)
	game.fx.ring(c, r * 0.7, Color(0.6, 0.55, 0.5), 0.45)
	game.fx.burst(c, Color(0.55, 0.52, 0.48), 20, r * 1.2, 0.4, 0.5, false)
	game.sfx.play("boom", c, 2.0)
	game.sfx.play("land", c, 4.0)
	game.shake_at(c, 0.8)
	for m: Mech in _foes_near(r):
		var pv := m.global_position - global_position
		pv.y = 0
		m.take_hit(dmg * power_mult(), pv.normalized() * 12.0 + Vector3.UP * 10.0, 0.5, self)


func _spawn(kind: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	if hot_mag:
		dmg *= 1.25
	# canon collé à un mur : la bouche dépasse de l'autre côté. Le projectile
	# part alors du point où le mur coupe la ligne buste -> bouche.
	var chest := global_position + Vector3.UP * 1.8
	var q := PhysicsRayQueryParameters3D.create(chest, pos, 1)
	var wh := get_world_3d().direct_space_state.intersect_ray(q)
	if not wh.is_empty():
		pos = (wh.position as Vector3) - (pos - chest).normalized() * 0.15
	game.spawn_projectile(self, kind, pos, v, dmg)


## Avancement du rechargement en cours (0 = début, 1 = fini).
func reload_progress() -> float:
	if reload_t <= 0.0:
		return 1.0
	return clampf(1.0 - reload_t / data.reload, 0.0, 1.0)


func _special() -> void:
	special_cd = data.special_cd
	match id:
		"spectre":
			cloak_t = 8.0
			game.fx.burst(hurt_center(), data.glow, 18, 5.0, 0.25, 0.4)
			game.sfx.play("emp", global_position, -4.0)
		"reaper":
			berserk_t = 7.0
			game.fx.burst(global_position + Vector3.UP * 1.6, data.glow, 24, 8.0, 0.3, 0.5)
			game.fx.ring(global_position + Vector3.UP * 0.3, 4.0, data.glow, 0.3)
			game.sfx.play("charge", global_position, 4.0)
			game.shake_at(global_position, 0.4)
		"lancer":
			orb_at = target.global_position if is_instance_valid(target) else global_position + facing() * 18.0
			orb_t = 1.4
			game.fx.marker(orb_at, 4.5, data.glow, 1.5)
			game.sfx.play("charge", global_position, 2.0)
		"hunter":
			for i in 3:
				var dr := Drone.new()
				game.world.add_child(dr)
				dr.setup(game, self, global_position + Vector3.UP * 3.0 + facing().rotated(Vector3.UP, i * 2.1) * 1.5)
			game.sfx.play("hook", global_position, 3.0)
		"tesla":
			storm_t = 5.0
			storm_tick = 0.0
			game.fx.ring(global_position + Vector3.UP * 1.2, 9.0, Color(1, 0.7, 0.3), 0.4)
			game.sfx.play("clack", global_position, 4.0)
		"breacher":
			var c := global_position + Vector3.UP * 1.2
			game.fx.explosion(c, 8.0, data.glow)
			game.sfx.play("boom", c, 4.0)
			game.shake_at(c, 1.0)
			for m: Mech in _foes_near(8.0):
				var pv := m.global_position - global_position
				pv.y = 0
				m.take_hit(70.0 * power_mult(), pv.normalized() * 22.0 + Vector3.UP * 9.0, 0.7, self)
			hp = maxf(1.0, hp - max_hp * 0.05)
		"warden":
			plasma_at = target.global_position if is_instance_valid(target) else global_position + facing() * 18.0
			plasma_rain = 6
			plasma_t = 0.6
			game.fx.marker(plasma_at, 5.0, data.glow, 1.6)
			game.sfx.play("charge", global_position, 2.0)
		"ronin":
			# iaï : coupe instantanée dans un cône devant soi
			game.fx.streak(hurt_center(), facing(), 8.0, data.glow, 0.25, 0.25)
			game.fx.streak(hurt_center(), facing(), 8.0, Color(1, 1, 1), 0.2, 0.1)
			game.sfx.play("swing", global_position, 6.0)
			game.sfx.play("dash", global_position, -2.0)
			for m: Mech in _foes_near(7.5):
				var to := m.global_position - global_position
				to.y = 0
				if to.normalized().dot(facing()) > 0.5:
					if m.take_hit(90.0 * power_mult(), to.normalized() * 10.0 + Vector3.UP * 3.0, 1.0, self, m.hurt_center(), to.normalized(), "heavy"):
						game.hitstop(0.15)
						game.fx.flash(m.hurt_center(), data.glow, 3.0)
		"titan":
			quake_t = 0.0
			quake_n = 3
			game.sfx.play("land", global_position, 6.0)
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
					target.jam_t = 2.5
					target.dash_lock = 2.5
					game.hitstop(0.08)
		"therm":
			flame_t = 2.0
			flame_tick = 0.0
			game.sfx.play("charge", global_position)
		"tank":
			# Forteresse : le blindage se verrouille, plus rien ne l'ébranle
			fortress_t = 6.0
			shout("FORTERESSE !")
			game.fx.ring(global_position + Vector3.UP * 0.4, 5.0, data.glow, 0.35)
			game.fx.ring(global_position + Vector3.UP * 2.0, 3.5, Color(1, 0.9, 0.4), 0.5)
			game.fx.burst(global_position + Vector3.UP * 1.6, Color(0.9, 0.9, 0.95), 16, 6.0, 0.3, 0.4)
			game.sfx.play("guard", global_position, 4.0)
			game.sfx.play("land", global_position, 4.0)
			game.shake_at(global_position, 0.5)
		"siege":
			# Barrage : marque la zone de l'ennemi, la pluie d'obus tombe 1 s après
			barrage_at = target.global_position if is_instance_valid(target) else global_position + facing() * 18.0
			barrage_t = 1.0
			shout("BARRAGE !")
			game.fx.marker(barrage_at, 5.5, Color(1, 0.2, 0.1), 1.3)
			game.fx.streak(global_position + Vector3.UP * 3.0, Vector3.UP, 12.0, Color(1, 0.4, 0.2), 0.5, 0.25)
			game.sfx.play("charge", global_position, 2.0)
		"knight":
			overdrive_t = 6.5
			shout("SURCHARGE !")
			game.fx.ring(global_position + Vector3.UP * 1.2, 4.0, data.glow, 0.3)
			game.fx.burst(global_position + Vector3.UP * 1.6, data.glow, 20, 9.0, 0.25, 0.35)
			game.sfx.play("emp", global_position, -2.0)
		"mil":
			# Salve de missiles en cloche sur la position de l'ennemi
			var top := global_position + Vector3.UP * 3.0 - facing() * 0.3
			var goal0 := target.global_position if is_instance_valid(target) else global_position + facing() * 15.0
			for i in 3:
				var goal := goal0 + Vector3(game.rng.randf_range(-2.2, 2.2), 0.3, game.rng.randf_range(-2.2, 2.2))
				var flat := goal - top
				var dy := flat.y
				flat.y = 0
				var t := 1.0 + flat.length() * 0.02 + i * 0.15
				var v := flat / t
				v.y = (dy + 0.5 * 30.0 * t * t) / t
				_spawn("mortar", top + Vector3(game.rng.randf_range(-0.3, 0.3), 0, 0), v, 45.0)
			game.sfx.play("launch", top, 1.0)
			game.sfx.play("gun70", top, -6.0)
			game.fx.burst(top, Color(0.6, 0.6, 0.6), 10, 4.0, 0.4, 0.6, false)
	_special_fx()


## Effets visuels du déclenchement (n'agit pas sur la simulation).
func _special_fx() -> void:
	if game == null or game.fx == null:
		return
	var g := global_position
	var col: Color = data.glow
	var fx = game.fx
	# l'énergie sort du réacteur, dans le dos
	if is_instance_valid(reactor) and not lost.has("reactor") and id != "spectre":
		fx.reactor_blast(reactor.global_position + Vector3.UP * 0.4, -facing(), col, 0.9)
	match id:
		"spectre":
			# brouillage optique : anneaux de balayage qui montent, puis plus rien
			for i in 5:
				fx.ring(g + Vector3.UP * (0.3 + i * 0.8), 2.4, Color(col, 0.8), 0.25 + i * 0.05)
			fx.shockwave(g + Vector3.UP * 0.1, 4.0, col, 0.3)
		"reaper", "bio":
			var red := Color(1, 0.15, 0.08)
			fx.cast(g, red, 1.1)
			fx.spiral(g + Vector3.UP * 0.4, Color(1, 0.55, 0.3), 12, 1.2, 5.0, 0.7)
		"lancer":
			fx.cast(g, col, 0.7)
			fx.column(orb_at, 40.0, 0.5, Color(1, 0.25, 0.15), 1.4)
			fx.shockwave(orb_at + Vector3.UP * 0.1, 4.5, Color(1, 0.25, 0.15), 1.2)
		"warden":
			fx.cast(g, col, 0.7)
			fx.column(plasma_at, 36.0, 0.6, col, 0.8)
			fx.shockwave(plasma_at + Vector3.UP * 0.1, 5.0, col, 0.7)
		"siege":
			fx.cast(g, Color(1, 0.35, 0.1), 0.8)
			fx.column(barrage_at, 36.0, 0.7, Color(1, 0.2, 0.1), 1.0)
		"ronin":
			fx.slash_arc(hurt_center(), facing(), 8.0, col)
			fx.shockwave(g + Vector3.UP * 0.1, 7.5, col, 0.25)
		"titan":
			fx.cast(g, col, 1.2)
			fx.shockwave(g + Vector3.UP * 0.1, 11.0, Color(1, 0.75, 0.4), 0.6)
		"breacher":
			fx.shockwave(g + Vector3.UP * 0.1, 9.0, col, 0.5)
			fx.column(g, 12.0, 2.0, Color(1, 0.8, 0.5), 0.35)
		"elec", "tesla":
			fx.cast(g, col, 1.0)
			fx.arc_burst(g + Vector3.UP * 1.4, 7.0, col, 8)
			fx.arc_burst(g + Vector3.UP * 1.4, 5.0, Color(1, 1, 1), 4)
		"therm":
			fx.cast(g, Color(1, 0.5, 0.1), 0.9)
			fx.spiral(g + Vector3.UP * 0.4, Color(1, 0.85, 0.3), 16, 1.4, 6.0, 0.7)
		"tank":
			fx.cast(g, col, 1.0)
			fx.dome(g, 4.2, Color(1, 0.9, 0.45), 0.6)
		_:
			fx.cast(g, col, 1.0)


## Aura discrète tant qu'une capacité de buff est active.
var _aura_t := 0.0


func _aura_fx(delta: float) -> void:
	if dead or cloak_t > 0.0 or game == null or game.fx == null:
		return
	var col := Color.BLACK
	if berserk_t > 0.0 or frenzy_t > 0.0:
		col = Color(1, 0.15, 0.08)
	elif overdrive_t > 0.0 or storm_t > 0.0:
		col = data.glow
	elif fortress_t > 0.0:
		col = Color(1, 0.9, 0.45)
	elif flame_t > 0.0:
		col = Color(1, 0.5, 0.1)
	else:
		return
	_aura_t -= delta
	if _aura_t <= 0.0:
		_aura_t = 0.22
		game.fx.aura(global_position, col)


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
		if to.length() < 9.0 and to.normalized().dot((dir + Vector3.UP * 0.05).normalized()) > 0.75 and reach_clear(target):
			if target.take_hit(8.0 * power_mult(), dir * 2.0, 0.0, self, target.random_hit_point(), dir):
				target.burn = maxf(target.burn, 2.5)


# ---------------------------------------------------------------- animation

## Orientation du châssis (simulation : sert aux parades et au corps à corps).
func _update_yaw(delta: float) -> void:
	var want := aim_yaw
	if state in ["melee", "heavy"] and melee_track and is_instance_valid(target) and not target.dead:
		var tt := target.global_position - global_position
		want = atan2(tt.x, tt.z)
		yaw = lerp_angle(yaw, want, clampf(30.0 * delta, 0.0, 1.0))
		return
	if look_dir != Vector3.ZERO:
		want = atan2(look_dir.x, look_dir.z)
	if radar_down() and look_dir == Vector3.ZERO:
		want += sin(game.tick * 0.067) * 0.25
	yaw = lerp_angle(yaw, want, clampf(16.0 / mass * delta, 0.0, 1.0))


var parry_plate: Node3D
var _pp_fill: ShaderMaterial
var _pp_edge: ShaderMaterial


## Bouclier de parade : cadre lumineux et voile léger devant le mecha.
## Blanc éclatant pendant la fenêtre parfaite, ambre ensuite (garde).
func _parry_visual() -> void:
	var on := state == "parry" and not dead
	var blade_parry := on and MELEE_WEAPON.has(cls) and not lost.has("arm_r")
	if not on or blade_parry:
		if parry_plate and parry_plate.visible:
			parry_plate.visible = false
		if blade_parry and game:
			# on pare avec l'arme : la lame en travers s'illumine
			var perfect_b := state_t <= PARRY_PERFECT
			var reach: float = float(MELEE_WEAPON[cls][2]) * 0.8
			var base_p := arm_r.to_global(Vector3(0, -0.6, 0))
			var tip := arm_r.to_global(Vector3(0, -reach, 0))
			var col := Color(0.9, 0.97, 1.0) if perfect_b else Color(1.0, 0.6, 0.2)
			game.fx.streak(tip, (tip - base_p).normalized(), base_p.distance_to(tip), col, 0.14 if perfect_b else 0.08, 0.05)
			if randf() < 0.25:
				game.fx.burst(base_p.lerp(tip, randf()), col, 1, 3.0, 0.08, 0.15)
		return
	if parry_plate == null:
		parry_plate = Node3D.new()
		parry_plate.top_level = true
		add_child(parry_plate)
		_pp_fill = PS1.fx_material(Color(1, 1, 1))
		_pp_edge = PS1.fx_material(Color(1, 1, 1))
		var fill := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(3.0, 2.8, 0.04)
		fill.mesh = fm
		fill.material_override = _pp_fill
		parry_plate.add_child(fill)
		# cadre : 4 barres, plus 2 barres en X au centre (bras croisés)
		for b in [[Vector3(3.1, 0.12, 0.06), Vector3(0, 1.4, 0), 0.0], [Vector3(3.1, 0.12, 0.06), Vector3(0, -1.4, 0), 0.0],
				[Vector3(0.12, 2.9, 0.06), Vector3(1.5, 0, 0), 0.0], [Vector3(0.12, 2.9, 0.06), Vector3(-1.5, 0, 0), 0.0],
				[Vector3(0.1, 3.6, 0.05), Vector3.ZERO, 40.0], [Vector3(0.1, 3.6, 0.05), Vector3.ZERO, -40.0]]:
			var e := MeshInstance3D.new()
			var em := BoxMesh.new()
			em.size = b[0]
			e.mesh = em
			e.material_override = _pp_edge
			e.position = b[1]
			e.rotation_degrees = Vector3(0, 0, b[2])
			parry_plate.add_child(e)
	parry_plate.visible = true
	var perfect := state_t <= PARRY_PERFECT
	var grow := clampf(state_t / 0.06, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(state_t * 28.0)
	if perfect:
		_pp_fill.set_shader_parameter("albedo", Color(0.7, 0.85, 1.0, 0.22))
		_pp_edge.set_shader_parameter("albedo", Color(0.9, 0.97, 1.0, 1.0))
	else:
		_pp_fill.set_shader_parameter("albedo", Color(1.0, 0.55, 0.15, 0.06 + 0.04 * pulse))
		_pp_edge.set_shader_parameter("albedo", Color(1.0, 0.6, 0.2, 0.45 + 0.2 * pulse))
	parry_plate.global_position = hurt_center() + facing() * 1.7 + Vector3.UP * 0.45
	parry_plate.global_transform.basis = Basis.looking_at(-facing(), Vector3.UP).scaled(Vector3(grow, grow, 1.0) * (1.35 if perfect else 1.22))


func _process(delta: float) -> void:
	if model == null:
		return
	if game and game.frozen():
		return
	if game and not dead:
		_leak(delta)
	if cut_t >= 0.0:
		cut_t += delta
		if state in ["parry", "dash", "stun", "throw", "heavy", "execute"] or dead:
			cut_t = -1.0
	_overheat_visual(delta)
	_parry_visual()
	_aura_fx(delta)
	# camouflage : silhouette qui scintille à peine
	var cl := cloak_t > 0.0 and not dead
	if cl != model.has_meta("cloaked"):
		if cl:
			model.set_meta("cloaked", true)
		else:
			model.remove_meta("cloaked")
		_set_vis_layer(self, (1 << (10 + clampi(player_index, 0, 4))) if cl else 1)
	var h := Vector3(velocity.x, 0, velocity.z)
	var local := h.rotated(Vector3.UP, -yaw)
	var spd := h.length()
	callout_t = maxf(0.0, callout_t - delta)
	_slash_fx()
	_speed_trails(delta, h, spd)
	_auras(delta)
	# Recul sous un coup : les pieds raclent le sol (poussière et étincelles)
	if (stun_t > 0.0 or hit_jerk > 0.3) and is_on_floor() and spd > 7.0 and randf() < 0.7:
		var foot := global_position + Vector3.UP * 0.15
		game.fx.burst(foot, Color(0.45, 0.4, 0.36), 2, 2.5, 0.35, 0.4, false)
		if randf() < 0.4:
			game.fx.burst(foot, Color(1, 0.75, 0.35), 2, 5.0, 0.15, 0.12)
	var lean_x := clampf(local.z * 0.012, -0.35, 0.35)
	var lean_z := clampf(-local.x * 0.012, -0.35, 0.35)
	# Inertie : le haut du châssis traîne quand on accélère, plonge et oscille
	# quand on freine (ressort amorti, plus mou pour les mechas lourds)
	if delta > 0.0:
		var acc := (local - sway_prev) / delta
		sway_prev = local
		acc = acc.limit_length(160.0)
		var goal := Vector2(-acc.z, acc.x) * 0.0032
		var stiff := 70.0 / mass
		sway_v += ((goal - sway) * stiff - sway_v * 9.0) * delta
		sway += sway_v * delta
		sway = sway.limit_length(0.4)
	lean_x += sway.x
	lean_z += sway.y
	var on_floor := is_on_floor()
	var old_phase := walk_phase
	var stride := 2.2 * (1.15 if mass > 1.3 else 1.0)
	walk_phase += delta * spd * PI / stride * (1.0 if local.z >= 0.0 else -1.0)
	# Sustentation : les patins soufflent sous les pieds, poussière quand on file
	var hovering := legs_lost() < 2 and not dead
	if not dead:
		hover_t += delta
	if hovering and on_floor and game and cloak_t <= 0.0:
		if randf() < 0.35 + spd * 0.03:
			for lg in [leg_l, leg_r]:
				var fp: Vector3 = lg.global_position + Vector3.DOWN * 1.45
				game.fx.burst(fp, data.glow, 1, 1.5, 0.12, 0.15)
		if spd > 6.0 and randf() < 0.5:
			game.fx.burst(global_position + Vector3.UP * 0.05 - h.normalized() * 0.6, Color(0.5, 0.45, 0.4), 2, 2.5, 0.3, 0.35, false)
	var gait := clampf(spd / 6.0, 0.0, 1.0) if on_floor else 0.0
	var vmax: float = maxf(data.speed * speed_mult(), 1.0)
	# à pleine vitesse : position de patineur de vitesse (groupé, bas, penché)
	var tuck := clampf((spd - vmax * 0.7) / (vmax * 0.35), 0.0, 1.0) if on_floor else 0.0
	var idle_k := 1.0 - gait
	# Repos : le châssis « respire » sur ses patins, transfère son poids d'une
	# jambe à l'autre et le buste balaie lentement le terrain.
	var breath := sin(hover_t * 1.35)
	var shift := sin(hover_t * 0.55)
	var body_y := breath * 0.055 * idle_k - 0.05 * gait
	var leg_a_l := 0.1 + 0.03 * shift * idle_k
	var leg_a_r := 0.1 - 0.03 * shift * idle_k
	var knee_l_a := 0.35 + 0.1 * maxf(shift, 0.0) * idle_k
	var knee_r_a := 0.35 + 0.1 * maxf(-shift, 0.0) * idle_k
	var leg_z_l := 0.0
	var leg_z_r := 0.0
	var idle_roll := shift * 0.03 * idle_k
	var idle_yaw := sin(hover_t * 0.37) * 0.08 * idle_k + sin(hover_t * 1.1) * 0.015 * idle_k
	# Patinage : poussées alternées. La jambe qui pousse part en arrière et vers
	# l'extérieur en se tendant, l'autre porte le poids, fléchie ; le châssis
	# bascule sur la jambe d'appui et le buste contre-tourne.
	var stroke_k := clampf((gait - 0.15) / 0.5, 0.0, 1.0) * (1.0 - tuck) if on_floor else 0.0
	var st := sin(walk_phase * 0.5)
	var pl := maxf(st, 0.0) * stroke_k # poussée jambe gauche
	var pr := maxf(-st, 0.0) * stroke_k # poussée jambe droite
	leg_a_l += -0.45 * pl + 0.2 * pr
	leg_a_r += -0.45 * pr + 0.2 * pl
	leg_z_l += -0.32 * pl
	leg_z_r += 0.32 * pr
	knee_l_a += -0.2 * pl + 0.45 * pr
	knee_r_a += -0.2 * pr + 0.45 * pl
	idle_roll += st * 0.09 * stroke_k
	idle_yaw += -st * 0.12 * stroke_k
	# Carre : en glissant, le mecha s'accroupit et plie les jambes vers où il
	# file (en avant, en arrière ou sur le côté).
	var carve_f := clampf(local.z / maxf(spd, 1.0), -1.0, 1.0) * gait
	var carve_s := clampf(-local.x / maxf(spd, 1.0), -1.0, 1.0) * gait
	body_y -= 0.26 * gait + 0.28 * tuck
	leg_a_l += 0.3 * carve_f * (1.0 - stroke_k * 0.5) + 0.15 * absf(carve_s) + 0.12 * tuck
	leg_a_r += 0.3 * carve_f * (1.0 - stroke_k * 0.5) - 0.1 * absf(carve_s) + 0.12 * tuck
	knee_l_a += 0.45 * gait + 0.25 * maxf(carve_s, 0.0) + 0.45 * tuck
	knee_r_a += 0.45 * gait + 0.25 * maxf(-carve_s, 0.0) + 0.45 * tuck
	lean_x += 0.22 * tuck
	var side_tilt := carve_s * 0.45
	var arm_l_x := -0.2 + sin(hover_t * 1.35 + 0.6) * 0.04 * idle_k + st * 0.35 * stroke_k + 0.75 * tuck
	var arm_r_x := -1.45 - recoil * 0.06 # le canon ne se relève (presque) pas : il recule
	var arm_r_z := 0.0
	var arm_l_z := 0.0
	var reload_twist := 0.0
	if reload_t > 0.0 and cls != "vanguard":
		# Rechargement en 4 temps : le bras-canon bascule et s'ouvre (douilles éjectées),
		# l'autre bras vient engager le nouveau chargeur, la culasse claque, retour en visée.
		var p := reload_progress()
		if reload_vis == 0:
			_reload_eject()
			reload_vis = 1
		if p < 0.2:
			var q := p / 0.2
			arm_r_x = lerpf(-1.45, -0.3, q)
			arm_r_z = 0.55 * q
		elif p < 0.7:
			var q := (p - 0.2) / 0.5
			arm_r_x = -0.3 + sin(q * PI * 2.0) * 0.06
			arm_r_z = 0.55
			arm_l_x = lerpf(-0.2, -1.25, minf(1.0, q * 2.5))
			arm_l_z = -0.55 * minf(1.0, q * 2.5)
			reload_twist = 0.28
		else:
			var q := (p - 0.7) / 0.3
			if reload_vis == 1:
				_reload_slam()
				reload_vis = 2
			arm_r_x = lerpf(-0.9, -1.45, q)
			arm_r_z = lerpf(0.55, 0.0, q)
			arm_l_x = lerpf(-1.25, -0.2, q)
			arm_l_z = lerpf(-0.55, 0.0, q)
			reload_twist = lerpf(0.28, 0.0, q)
	else:
		reload_vis = 0
	if cls == "vanguard":
		arm_r_x = -1.55 if blocking else -0.9
	# Garde de combat à l'arrêt : jambes écartées et décalées, genoux pliés,
	# châssis bas et penché en avant, buste tourné, bras libre levé en garde.
	var guard_k := 0.0
	if on_floor and state == "move" and legs_lost() == 0 and not dead:
		guard_k = 1.0 - gait
	body_y -= 0.06 * guard_k
	leg_a_l += 0.08 * guard_k
	leg_a_r -= 0.04 * guard_k
	knee_l_a += 0.1 * guard_k
	knee_r_a += 0.12 * guard_k
	if reload_t <= 0.0 and cls != "lancer":
		arm_l_x = lerpf(arm_l_x, -0.35, guard_k)
		arm_l_z = lerpf(arm_l_z, -0.08, guard_k)
	var torso_y := 0.08 * guard_k + idle_yaw
	# sustentation : le mecha s'incline dans le sens de la glisse, comme un patineur
	var roll := (clampf(-local.x * 0.012, -0.2, 0.2) if hovering else 0.0) + idle_roll
	if wallrun:
		roll = -wallrun_side * 0.4 # le châssis penche, pieds contre le mur
	if not on_floor and not wallrun:
		var vy := clampf(velocity.y / 14.0, -1.0, 1.0)
		var up := maxf(vy, 0.0)
		var down := maxf(-vy, 0.0)
		leg_a_l = 0.35 + 0.35 * up + 0.05 * down
		leg_a_r = -0.05 + 0.45 * up - 0.1 * down
		knee_l_a = 0.5 + 0.9 * up + 0.05 * down
		knee_r_a = 0.35 + 1.1 * up + 0.1 * down
		leg_z_l = -0.12 * down
		leg_z_r = 0.12 * down
		body_y = 0.0
		lean_x += 0.12 * up - 0.06 * down
		arm_l_z = -0.35 * down
		arm_l_x = lerpf(arm_l_x, -0.6, down)
	if wallrun and not on_floor:
		# course sur le mur : foulées rapides, pieds plaqués contre la paroi
		var wp := sin(walk_phase * 1.2)
		leg_a_l = 0.25 + wp * 0.55
		leg_a_r = 0.25 - wp * 0.55
		knee_l_a = 0.7 + maxf(-wp, 0.0) * 0.6
		knee_r_a = 0.7 + maxf(wp, 0.0) * 0.6
		leg_z_l = -wallrun_side * 0.35
		leg_z_r = -wallrun_side * 0.35
		arm_l_z = wallrun_side * 0.5
		body_y = -0.1
	match state:
		"slide":
			# glissade au sol : une jambe tendue devant, l'autre repliée dessous,
			# buste couché en arrière et vrillé, bras libre écarté pour l'équilibre
			var a := clampf(state_t / 0.1, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var jit := sin(hover_t * 40.0) * 0.015
			body_y = lerpf(body_y, -0.9, a)
			lean_x = lerpf(lean_x, -0.42 + jit, a)
			leg_a_l = lerpf(leg_a_l, 1.35, a)
			knee_l_a = lerpf(knee_l_a, 0.08, a)
			leg_a_r = lerpf(leg_a_r, 0.15, a)
			knee_r_a = lerpf(knee_r_a, 1.75, a)
			leg_z_r = 0.25 * a
			torso_y = 0.35 * a
			arm_l_x = lerpf(arm_l_x, -0.55, a)
			arm_l_z = -0.75 * a
			roll = clampf(-local.x * 0.02, -0.3, 0.3) + jit
		"dash":
			# impulsion : le châssis se ramasse une fraction de seconde puis part,
			# couché dans le sens du dash, genoux repliés, jambes qui traînent
			var b := clampf(state_t / 0.07, 0.0, 1.0)
			var hsp := maxf(Vector2(local.x, local.z).length(), 1.0)
			var df := clampf(local.z / hsp, -1.0, 1.0)
			var ds := clampf(-local.x / hsp, -1.0, 1.0)
			var crouch := sin(b * PI) * 0.25
			body_y = -0.22 - crouch
			lean_x = 0.55 * df * b - 0.1 * (1.0 - b)
			roll = 0.5 * ds * b
			leg_a_l = -0.45 * df * b + 0.25
			leg_a_r = -0.7 * df * b + 0.35
			knee_l_a = 0.8 + 0.4 * b
			knee_r_a = 1.15 + 0.3 * b
			leg_z_l = -0.45 * ds * b
			leg_z_r = -0.45 * ds * b
			torso_y = -0.25 * ds * b
			arm_l_x = lerpf(arm_l_x, 0.95 * maxf(df, 0.0) - 0.4 * maxf(-df, 0.0), b)
			arm_l_z = 0.35 * ds * b
		"ram":
			# épaule en avant, châssis ramassé
			lean_x = 0.55
			torso_y = -0.7
			arm_l_x = -0.4
			arm_r_x = 0.3
			body_y -= 0.2
			leg_a_l = 0.6
			leg_a_r = -0.6
		"melee":
			# Quatre temps : armement lent (on lit le coup), frappe très sèche,
			# poursuite (le poids de l'arme emporte le châssis), retour en garde.
			var hat: float = 0.2 / data.melee_speed
			var dur_m: float = ((0.52 if combo < 2 else 0.72) / data.melee_speed) if melee_kind == "normal" else 0.4
			var wnd := hat * 0.78
			var hend := hat + 0.035
			var t := state_t
			var weapon2: bool = arm_r.has_meta("grip_melee") and not lost.has("arm_r")
			var pat: int = combo if melee_kind == "normal" else (swing_n + 2) % 3
			if melee_kind == "stab" and cls == "striker":
				pat = 3 # estoc
			if melee_kind == "kick":
				leg_a_r = _arc4(t, wnd, hend, dur_m, 0.0, -0.5, 1.7, 1.2)
				knee_r_a = _arc4(t, wnd, hend, dur_m, 0.3, 1.4, 0.0, 0.2)
				lean_x = _arc4(t, wnd, hend, dur_m, 0.0, 0.15, -0.35, -0.3)
				torso_y = TW * _arc4(t, wnd, hend, dur_m, 0.0, 0.4, -0.3, -0.35)
			elif weapon2 or melee_kind == "stab":
				pass # coupe d'épée : voir plus bas (cut_t)
			else:
				# armes à feu : crochet du poing gauche, coup de crosse, poing abattu
				match pat:
					0:
						arm_l_x = _arc4(t, wnd, hend, dur_m, -0.3, -1.0, -1.65, -1.5)
						arm_l_z = _arc4(t, wnd, hend, dur_m, 0.0, 0.7, -0.45, -0.55)
						torso_y = TW * _arc4(t, wnd, hend, dur_m, 0.0, 1.0, -0.8, -0.95)
						lean_x = _arc4(t, wnd, hend, dur_m, 0.0, -0.15, 0.3, 0.32)
					1:
						arm_r_x = _arc4(t, wnd, hend, dur_m, -1.45, -0.7, -1.75, -1.6)
						arm_r_z = _arc4(t, wnd, hend, dur_m, 0.0, -0.6, 0.55, 0.6)
						torso_y = TW * _arc4(t, wnd, hend, dur_m, 0.0, -1.0, 0.85, 1.0)
						lean_x = _arc4(t, wnd, hend, dur_m, 0.0, -0.12, 0.28, 0.3)
					_: # grand crochet horizontal du poing gauche
						arm_l_x = _arc4(t, wnd, hend, dur_m, -0.3, -1.4, -1.6, -1.5)
						arm_l_z = _arc4(t, wnd, hend, dur_m, 0.0, 1.0, -0.6, -0.7)
						torso_y = TW * _arc4(t, wnd, hend, dur_m, 0.0, 1.3, -1.1, -1.3)
						lean_x = _arc4(t, wnd, hend, dur_m, 0.0, -0.1, 0.26, 0.3)
						body_y += _arc4(t, wnd, hend, dur_m, 0.0, -0.12, -0.35, -0.4)
				leg_a_l = _arc4(t, wnd, hend, dur_m, 0.0, -0.1, 0.45, 0.45)
				leg_a_r = _arc4(t, wnd, hend, dur_m, 0.0, 0.12, -0.38, -0.4)
				knee_l_a = _arc4(t, wnd, hend, dur_m, 0.15, 0.35, 0.6, 0.65)
				knee_r_a = _arc4(t, wnd, hend, dur_m, 0.15, 0.3, 0.4, 0.45)
		"parry":
			# bras croisés en X devant le cockpit, levés d'un coup sec
			var snap := clampf(state_t / 0.07, 0.0, 1.0)
			var over := sin(snap * PI) * 0.35 # léger dépassement à l'ouverture
			arm_l_x = lerpf(-0.3, -1.75, snap) - over
			arm_r_x = lerpf(-0.3, -1.75, snap) - over
			arm_l_z = 0.55 * snap
			arm_r_z = -0.55 * snap
			torso_y = 0.0
			lean_x = 0.22 * snap
			body_y -= 0.25 * snap
			knee_l_a = 0.4 + 0.5 * snap
			knee_r_a = 0.4 + 0.5 * snap
		"heavy":
			if heavy_strike < 0.0:
				# armement : le bras part loin derrière, le châssis se tord
				var w := clampf(state_t / 0.3, 0.0, 1.0)
				arm_l_x = lerpf(-0.2, 1.1, w)
				torso_y = lerpf(0.0, -1.1, w)
				lean_x = -0.2
				body_y -= 0.15 * w
				knee_l_a = 0.5
				knee_r_a = 0.5
				if heavy_charging:
					torso_y += sin(Time.get_ticks_msec() * 0.06) * 0.06 * (1.0 + heavy_charge)
			else:
				var t2 := clampf((state_t - heavy_strike) / 0.12, 0.0, 1.0)
				arm_l_x = lerpf(1.1, -2.4, t2)
				torso_y = lerpf(-1.1, 0.9, t2)
				lean_x = 0.45
				leg_a_l = 0.5
				leg_a_r = -0.5
		"throw":
			if throw_ok:
				var lift := clampf(state_t / 0.3, 0.0, 1.0)
				arm_l_x = lerpf(-1.6, -3.0, lift)
				arm_r_x = lerpf(-1.6, -3.0, lift)
				lean_x = lerpf(0.2, -0.4, lift)
			else:
				arm_l_x = -1.7
				arm_r_x = -1.7
				lean_x = 0.35
		"dashstrike":
			lean_x = 0.6
			arm_l_x = 0.9
			torso_y = -0.6
			leg_a_l = -0.6
			leg_a_r = 0.6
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
	var model_y := 0.5 # en vol à un demi-mètre (le balancement est dans body_y)
	match legs_lost():
		1:
			roll += 0.12 * (1.0 if lost.has("leg_r") else -1.0)
			body_y -= 0.15 + absf(sin(hover_t * 3.0)) * 0.06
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
	if state == "melee" or cutting:
		k = clampf(k * 2.6, 0.0, 1.0) # le geste n'est pas amorti : la frappe claque
	model.rotation.x = lerpf(model.rotation.x, lean_x, k)
	model.rotation.z = lerpf(model.rotation.z, lean_z + roll, k)
	model.position.y = lerpf(model.position.y, model_y, k)
	hips.position.y = lerpf(hips.position.y, 1.5 + body_y, clampf(k * 2.0, 0.0, 1.0))
	torso.rotation.y = lerpf(torso.rotation.y, torso_y + reload_twist, k)
	leg_l.position.y = hips.position.y
	leg_r.position.y = hips.position.y
	# Striker : jambes inversées (cuisse vers l'arrière, tibia vers l'avant)
	var rt := 0.0
	var rk := 0.0
	if cls == "striker" and legs_lost() < 2:
		rt = -0.45
		rk = -0.9
		knee_l_a = -knee_l_a * 0.6
		knee_r_a = -knee_r_a * 0.6
	leg_l.rotation.x = lerpf(leg_l.rotation.x, -leg_a_l - rt, k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -leg_a_r - rt, k)
	# Hangar : suspendu aux chaînes, inerte (jambes ballantes, tête basse)
	var hung: bool = has_meta("garage_home") and not (input is DemoInput and (input as DemoInput).active)
	if hung:
		leg_a_l = 0.04 + sin(hover_t * 0.9) * 0.03
		leg_a_r = -0.02 + sin(hover_t * 0.9 + 1.0) * 0.03
		knee_l_a = 0.12
		knee_r_a = 0.16
		guard_k = 0.0
		side_tilt = 0.0
		leg_z_l = 0.0
		leg_z_r = 0.0
	var tilt := side_tilt if state == "move" else 0.0
	leg_l.rotation.z = lerpf(leg_l.rotation.z, -0.04 * guard_k + tilt + leg_z_l, k)
	leg_r.rotation.z = lerpf(leg_r.rotation.z, 0.04 * guard_k + tilt + leg_z_r, k)
	torso.rotation.x = lerpf(torso.rotation.x, 0.04 * guard_k, k)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, knee_l_a + rk, k)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, knee_r_a + rk, k)
	# Coupe d'épée en cours : le buste, le bassin et les jambes suivent la lame
	cutting = false
	if cut_t >= 0.0 and not dead and state in ["melee", "move", "slide", "fall", "air"] and not lost.has("arm_r") and arm_r.has_meta("grip_melee"):
		var cp := _cut_pose(cut_t)
		if int(cp[2]) >= 4:
			cut_t = -1.0
		else:
			cutting = true
			cut_dir = cp[0]
			cut_tan = cp[1]
			var ph: int = cp[2]
			var yaw_b := atan2(cut_dir.x, cut_dir.z)
			var hat: float = 0.2 / data.melee_speed
			var thrust := cut_pat == 3
			# le buste vrille avec la lame (épaule de l'arme en arrière à l'armement)
			torso_y = clampf(yaw_b * 0.6, -1.15, 1.25)
			if thrust:
				torso_y = 0.75 if ph == 0 else -0.35
			# appuis : armement en arrière, pas en avant à l'impact, poids qui suit
			var w0 := clampf(cut_t / (hat * 0.6), 0.0, 1.0)
			var w1 := clampf((cut_t - hat * 0.6) / (hat * 0.4), 0.0, 1.0)
			var back: float = 1.0 - w1 if ph <= 1 else 0.0
			var fwd: float = w1 if ph <= 1 else (1.0 if ph == 2 else maxf(0.0, 1.0 - (cut_t - hat) / (0.48 / data.melee_speed)))
			var heavy_k := 1.35 if cut_pat == 2 or cls == "titan" else 1.0
			lean_x = -0.14 * w0 * back + (0.3 + (0.15 if thrust else 0.0)) * fwd * heavy_k
			body_y += 0.06 * w0 * back - 0.3 * fwd * heavy_k
			leg_a_r = -0.25 * w0 * back + 0.55 * fwd * (1.3 if thrust else 1.0)
			leg_a_l = 0.15 * w0 * back - 0.4 * fwd
			knee_r_a = 0.2 + 0.25 * w0 * back + 0.55 * fwd
			knee_l_a = 0.2 + 0.35 * w0 * back + 0.35 * fwd
	# Hors combat (hangar, menus) : armes baissées, bras le long du corps
	if game and not game.fighting and not dead:
		arm_r_x = -0.6 if cls == "lancer" else -0.22
		arm_l_x = -0.15
		arm_l_z = -0.06
	if has_meta("garage_home") and not (input is DemoInput and (input as DemoInput).active):
		# pendu : bras qui tombent droits le long du corps
		arm_r_x = 0.05
		arm_l_x = 0.05
		arm_l_z = 0.05
		arm_r_z = -0.05
	# les bras ballottent avec l'inertie
	arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_l_x - sway.x * 0.9, k)
	var hung_g: bool = has_meta("garage_home") and not (input is DemoInput and (input as DemoInput).active)
	var striking: bool = state in ["melee", "heavy", "throw", "execute", "slam", "dashstrike"]
	var in_guard: bool = not cutting and not striking and not hung_g and not dead and arm_r.has_meta("grip_melee") and not lost.has("arm_r") and GUARDS.has(cls) and state not in ["dash", "stun"]
	if not in_guard:
		arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_r_x - sway.x * 0.5, k)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, arm_r_z, k)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, arm_l_z, k)
	guard_bl = lerpf(guard_bl, 1.0 if in_guard else 0.0, clampf(k * 1.4, 0.0, 1.0))
	if in_guard:
		var gd: Array = REST_GUARD if (game and not game.fighting) else GUARDS[cls]
		if state == "parry" or guarding:
			gd = PARRY_GUARD
		var d0: Vector3 = (gd[0] as Vector3).normalized()
		# léger mouvement de respiration dans la garde
		d0 = (d0 + Vector3(0, sin(hover_t * 1.35) * 0.03, 0)).normalized()
		var e0: Vector3 = gd[1]
		e0 = (e0 - d0 * e0.dot(d0))
		if e0.length() < 0.05:
			e0 = Vector3(0, 0, 1) - d0 * d0.z
		var yb0 := -d0
		var zb0 := e0.normalized()
		var tb := Basis(yb0.cross(zb0).normalized(), yb0, zb0).orthonormalized()
		arm_r.basis = Basis(arm_r.basis.get_rotation_quaternion().slerp(tb.get_rotation_quaternion(), clampf(k * 1.4, 0.0, 1.0)))
	if cutting:
		# direction de la lame dans le repère du buste (qui a déjà vrillé)
		var d := cut_dir.rotated(Vector3.UP, -torso.rotation.y).normalized()
		var tg := cut_tan.rotated(Vector3.UP, -torso.rotation.y)
		tg = (tg - d * tg.dot(d))
		if tg.length() < 0.05:
			tg = Vector3(0, 1, 0) - d * d.y
		tg = tg.normalized()
		var yb := -d
		var zb := tg # le tranchant (axe +Z de la lame) ouvre le chemin
		var xb := yb.cross(zb).normalized()
		var target_b := Basis(xb, yb, zb).orthonormalized()
		arm_r.basis = Basis(arm_r.basis.get_rotation_quaternion().slerp(target_b.get_rotation_quaternion(), clampf(k * 2.2, 0.0, 1.0)))
	# Recul dans l'axe : le bras-canon part en arrière d'un coup sec puis revient
	if not arm_r.has_meta("rest"):
		arm_r.set_meta("rest", arm_r.position)
	var kick_back: float = recoil * recoil * clampf(data.recoil / 7.0, 0.5, 1.6) * 0.55
	# en garde, les mains viennent devant le buste (poignée au centre, comme à l'épée)
	var gofs := Vector3.ZERO
	if guard_bl > 0.01:
		var sh: Vector3 = arm_r.get_meta("rest")
		var parry_up := 1.0 if (state == "parry" or guarding) else 0.0
		gofs = Vector3(-absf(sh.x) * 0.55 * signf(sh.x), -0.3 + parry_up * 0.25, 0.5 + parry_up * 0.35) * guard_bl
	arm_r.position = arm_r.get_meta("rest") + gofs + Vector3(0, 0, -kick_back)
	var arm_s := 1.45 if frenzy_t > 0.0 else 1.0
	arm_l.scale = arm_l.scale.lerp(Vector3.ONE * arm_s, k)
	# Lancer : le fusil de précision se tient à deux mains. Le bras droit ramène
	# le fusil devant l'axe du corps, la main gauche saisit le fût sous le canon
	# (en garde, en visée et au tir ; elle le lâche seulement pour frapper).
	var in_strike: bool = state in ["melee", "heavy", "throw", "execute", "slam"]
	var hung_now: bool = has_meta("garage_home") and not (input is DemoInput and (input as DemoInput).active)
	if arm_r.has_meta("grip") and not hung_now and not dead and not lost.has("arm_l") and not lost.has("arm_r") and (not in_strike or arm_r.has_meta("grip_melee")):
		if not in_strike and not cutting and not (arm_r.has_meta("grip_melee") and GUARDS.has(cls)):
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.4, k)
		var grip: Vector3 = arm_l.get_parent().to_local(arm_r.to_global(arm_r.get_meta("grip")))
		var to_grip := grip - arm_l.position
		if to_grip.length() > 0.2:
			var dir := to_grip.normalized()
			var b := Basis(Quaternion(Vector3.DOWN, dir))
			# avant-bras télescopique : la main arrive pile sur la poignée avant
			var reach := clampf(to_grip.length() / 1.45, 1.0, 1.4)
			arm_l.basis = b * Basis.from_scale(Vector3(1.0, reach, 1.0))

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
		shadow.visible = false # ombre portée réelle (soleil) : plus de pastille
		shadow.global_position = r.position + Vector3.UP * 0.04
		var s := clampf(1.0 - (global_position.y - r.position.y) / 14.0, 0.3, 1.0)
		shadow.scale = Vector3(s, 1, s)
	else:
		shadow.visible = false


## Pose d'un coup en quatre temps : repos -> armement (v1, lent, ease in-out)
## -> impact (v2, très sec) -> poursuite (v3) -> retour au repos en fin de coup.
const TW := -1.0 # sens de torsion du buste pendant les frappes

## Coupes d'épée à deux mains, comme à l'escrime médiévale. Repère du châssis :
## +X = côté de l'arme, +Y = haut, +Z = devant. Pour chaque coupe :
## [armement, impact, fin du geste]. La lame suit un arc courbe de l'armement à
## la fin en passant par l'impact (devant, à hauteur d'épaule).
const CUTS := [
	# 0 : coupe haute (oberhau) - de l'épaule, en diagonale vers la hanche opposée
	[Vector3(0.55, 0.7, -0.45), Vector3(0.05, 0.1, 1.0), Vector3(-0.85, -0.35, 0.5)],
	# 1 : coupe de revers horizontale (mittelhau) - de l'autre côté vers le côté de l'arme
	[Vector3(-0.75, 0.3, 0.4), Vector3(0.0, 0.05, 1.0), Vector3(0.9, -0.05, 0.3)],
	# 2 : coupe de colère (zornhau) - grand armement derrière l'épaule, coupe lourde
	[Vector3(0.5, 0.8, -0.65), Vector3(0.0, 0.05, 1.0), Vector3(-0.85, -0.4, 0.4)],
	# 3 : estoc - la lame reste pointée, tout le corps part en avant
	[Vector3(0.3, 0.05, 1.0), Vector3(0.0, 0.0, 1.0), Vector3(-0.05, -0.05, 1.0)],
]
const GUARD := Vector3(0.2, 0.35, 1.0) # garde haute, pointe vers l'adversaire
## Gardes des armes de corps à corps, inspirées de l'escrime médiévale
## (repère du châssis : +X côté de l'arme, +Y haut, +Z devant) :
## [direction de la lame, sens du tranchant]
const GUARDS := {
	# Pflug (la charrue) : poignée basse, pointe montante vers le visage adverse
	"vanguard": [Vector3(-0.3, 0.35, 0.9), Vector3(0, 1, 0)],
	# Vom Tag haut, comme le hasso japonais : lame dressée près de l'épaule
	"ronin": [Vector3(0.1, 0.95, -0.2), Vector3(0, 0, 1)],
	# Zornhut / lame sur l'épaule : l'épée-tronçonneuse repose derrière l'épaule
	"titan": [Vector3(0.15, 0.5, -0.85), Vector3(0, 1, 0)],
	# marteau tenu en travers du corps, tête haute, prêt à s'abattre
	"brawler": [Vector3(-0.45, 0.7, 0.55), Vector3(0, 0, 1)],
	# lance basse, pointe vers l'adversaire (garde de la queue / Alber de lance)
	"striker": [Vector3(-0.15, -0.12, 1.0), Vector3(0, -1, 0)],
}
## Parade : l'arme barre l'avant du mecha, lame en travers devant la poitrine
const PARRY_GUARD := [Vector3(-0.95, 0.3, 0.35), Vector3(0, 0, 1)]
## Hors combat : arme au repos, pointe vers le sol devant (Alber)
const REST_GUARD := [Vector3(-0.2, -0.8, 0.55), Vector3(0, 0, 1)]


## Direction de garde de l'arme de corps à corps (repère du châssis).
func guard_dir() -> Vector3:
	return (GUARDS.get(cls, [GUARD, Vector3(0, 1, 0)])[0] as Vector3).normalized()


## Direction de la lame et sens du tranchant pendant la coupe (temps t).
## Renvoie [direction, tangente, phase] ; phase : 0 armement, 1 coupe, 2 fin, 3 retour.
func _cut_pose(t: float) -> Array:
	var hat: float = 0.2 / data.melee_speed
	var wnd := hat * 0.6
	var fol: float = 0.16 / data.melee_speed
	var rec: float = 0.32 / data.melee_speed
	var c: Array = CUTS[cut_pat]
	var W: Vector3 = (c[0] as Vector3).normalized()
	var I: Vector3 = (c[1] as Vector3).normalized()
	var F: Vector3 = (c[2] as Vector3).normalized()
	var G := guard_dir()
	var tan := (F - W).normalized()
	if t < wnd:
		var x := clampf(t / wnd, 0.0, 1.0)
		x = x * x * (3.0 - 2.0 * x)
		return [cut_from.normalized().slerp(W, x), tan, 0]
	var u := 0.0
	if t < hat:
		var x: float = (t - wnd) / maxf(hat - wnd, 0.001)
		u = 0.5 * x * x # la lame accélère jusqu'à l'impact
	elif t < hat + fol:
		var x: float = (t - hat) / fol
		u = 0.5 + 0.5 * (1.0 - (1.0 - x) * (1.0 - x)) # puis le poids l'emporte et freine
	else:
		var x: float = clampf((t - hat - fol) / rec, 0.0, 1.0)
		x = x * x * (3.0 - 2.0 * x)
		return [F.slerp(G, x), (G - F).normalized(), 3 if x < 1.0 else 4]
	var a := W.slerp(I, u)
	var b := I.slerp(F, u)
	var d := a.slerp(b, u)
	var ph := 1 if t < hat else 2
	return [d, tan, ph]

static func _arc4(t: float, wnd: float, hend: float, dur: float, v0: float, v1: float, v2: float, v3: float) -> float:
	if t < wnd:
		var w := clampf(t / maxf(wnd, 0.001), 0.0, 1.0)
		return lerpf(v0, v1, w * w * (3.0 - 2.0 * w))
	if t < hend:
		var s := clampf((t - wnd) / maxf(hend - wnd, 0.001), 0.0, 1.0)
		return lerpf(v1, v2, 1.0 - pow(1.0 - s, 3.0))
	var fol := hend + 0.16
	if t < fol:
		return lerpf(v2, v3, 1.0 - pow(1.0 - (t - hend) / 0.16, 2.0))
	var r := clampf((t - fol) / maxf(dur - fol, 0.05), 0.0, 1.0)
	return lerpf(v3, v0, r * r * (3.0 - 2.0 * r))


static func _ease_in(x: float) -> float:
	return x * x


static func _ease_out(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)


## Nom de capacité affiché au-dessus du mecha, visible par les deux joueurs.
func shout(t: String, dur := 1.3) -> void:
	callout = t
	callout_t = dur


## Traînées de vitesse : plus on va vite, plus il y en a.
func _speed_trails(delta: float, h: Vector3, spd: float) -> void:
	if game == null or dead:
		return
	# dash : les patins et le dos crachent de longues flammes de propulseur
	if state == "dash" and cloak_t <= 0.0 and h.length() > 1.0:
		var back := -h.normalized()
		for lg in [leg_l, leg_r]:
			var fp: Vector3 = (lg as Node3D).global_position + Vector3.DOWN * 1.3
			game.fx.streak(fp + back * 0.6, back, 2.2 + randf() * 1.2, Color(1, 1, 1), 0.08, 0.16)
			game.fx.streak(fp + back * 1.0, back, 3.4 + randf() * 1.6, data.glow, 0.14, 0.32)
		if is_instance_valid(reactor):
			game.fx.streak(reactor.global_position + back * 0.8, back + Vector3.UP * 0.15, 2.6, data.glow, 0.12, 0.38)
	var fast: bool = state in ["dash", "dashstrike", "ram"] or boosting or (state == "slide") or spd > data.speed * 1.3
	if not fast:
		return
	trail_t -= delta
	if trail_t > 0.0:
		return
	trail_t = 0.025
	var v := velocity
	if v.length() < 4.0:
		return
	var d := v.normalized()
	var side := d.cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var ln := clampf(v.length() * 0.09, 1.0, 4.5)
	var col: Color = data.glow
	# pieds, épaules, réacteur
	for p in [global_position + Vector3.UP * 0.3 + side * 0.5, global_position + Vector3.UP * 0.3 - side * 0.5,
			hurt_center() + side * 1.0 + Vector3.UP * 0.6, hurt_center() - side * 1.0 + Vector3.UP * 0.6]:
		fx_streak(p, d, ln, col)
	if state in ["dash", "dashstrike", "ram"]:
		game.fx.streak(hurt_center() + Vector3(randf_range(-0.6, 0.6), randf_range(-0.8, 0.8), randf_range(-0.6, 0.6)), d, ln * 1.2, Color(1, 1, 1), 0.1, 0.04)


func fx_streak(p: Vector3, d: Vector3, ln: float, col: Color) -> void:
	game.fx.streak(p, d, ln, col, 0.14, 0.06)


## Effets persistants des capacités : bulle de Forteresse, aura de Surcharge,
## écran de contre, frénésie.
func _auras(delta: float) -> void:
	if game == null:
		return
	var want := fortress_t > 0.0 or overdrive_t > 0.0 or frenzy_t > 0.0
	if want and aura == null:
		aura = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 8
		sm.rings = 5
		aura.mesh = sm
		aura_mat = PS1.fx_material(data.glow)
		aura.material_override = aura_mat
		add_child(aura)
	if aura:
		aura.visible = want and not dead
		if aura.visible:
			var t := Time.get_ticks_msec() / 1000.0
			var col: Color
			var r := 2.6
			if fortress_t > 0.0:
				col = Color(1.0, 0.75, 0.1, 0.1 + 0.05 * sin(t * 10.0))
				r = 2.7
				if fortress_t < 1.0 and int(t * 12.0) % 2 == 0:
					col.a = 0.05 # clignote avant de s'éteindre
			elif overdrive_t > 0.0:
				col = Color(1.0, 0.25, 0.2, 0.08 + 0.06 * absf(sin(t * 16.0)))
				r = 2.4 + 0.15 * sin(t * 20.0)
				if randf() < 0.5:
					game.fx.streak(global_position + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)), Vector3.UP, randf_range(1.0, 2.5), Color(1, 0.5, 0.3), 0.2, 0.07)
			else:
				col = Color(0.9, 0.1, 0.15, 0.07 + 0.05 * sin(t * 8.0))
			aura_mat.set_shader_parameter("albedo", col)
			aura.position = Vector3(0, 1.9 if not legless() else 1.0, 0)
			aura.scale = Vector3(r, r * 1.05, r)
			aura.rotation.y += delta * 1.5
	# écran de contre : plaque lumineuse devant le Blade
	if counter_t > 0.0 and plate == null:
		plate = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0, 2.6, 0.08)
		plate.mesh = bm
		plate_mat = PS1.fx_material(data.glow)
		plate.material_override = plate_mat
		add_child(plate)
	if plate:
		plate.visible = counter_t > 0.0 and not dead
		if plate.visible:
			var f := facing()
			plate.global_position = global_position + Vector3.UP * 2.0 + f * 1.3
			plate.look_at(plate.global_position + f, Vector3.UP)
			var a := 0.35 + 0.25 * absf(sin(Time.get_ticks_msec() / 40.0))
			plate_mat.set_shader_parameter("albedo", Color(data.glow, a))


## Traînée de l'arme : la pointe de la lame (ou le poing) laisse une nappe
## de lumière qui suit exactement son vrai trajet pendant la frappe.
var _tip_prev := Vector3.ZERO
var _tip_on := false

func _slash_fx() -> void:
	if game == null or state != "melee":
		_tip_on = false
		return
	var hat: float = 0.2 / data.melee_speed
	var t := state_t
	if t < hat * 0.7 or t > hat + 0.2:
		_tip_on = false
		return
	var weapon2: bool = arm_r.has_meta("grip_melee") and not lost.has("arm_r")
	if weapon2 and (cut_t < hat * 0.6 or cut_t > hat + 0.16 / data.melee_speed):
		_tip_on = false # traînée seulement pendant la coupe, pas au retour en garde
		return
	var arm: Node3D = arm_r if (weapon2 or melee_kind == "stab" or (melee_kind == "normal" and combo == 1 and not weapon2)) else arm_l
	if melee_kind == "kick" or not is_instance_valid(arm):
		_tip_on = false
		return
	var reach := (1.0 + _melee_range()) if arm == arm_r and (weapon2 or melee_kind == "stab") else 1.7
	var tip: Vector3 = arm.to_global(Vector3(0, -reach, 0))
	var mid: Vector3 = arm.to_global(Vector3(0, -reach * 0.55, 0))
	if _tip_on:
		var seg := tip - _tip_prev
		if seg.length() > 0.05:
			var hot: bool = t < hat + 0.06
			var col: Color = data.glow
			var fin := combo == 2 and melee_kind == "normal"
			game.fx.streak(tip, seg, seg.length() + 0.2, Color(1, 1, 1) if hot else col, 0.2, 0.16 * (1.35 if fin else 1.0))
			game.fx.streak(mid.lerp(tip, 0.5), seg * 0.75, seg.length() * 0.75 + 0.15, col, 0.24, 0.42 * (1.35 if fin else 1.0))
	if not slash_done and t >= hat:
		slash_done = true
		game.sfx.play("swing", global_position, 6.0 if combo == 2 else 3.0)
	_tip_prev = tip
	_tip_on = true


## Intérieur visible à l'arrachement : armature, tige d'actionneur,
## câbles sectionnés qui pendent, braise au point de rupture.
func _stump_guts(stump: Node3D, part: String) -> void:
	var frame := PS1.material(Color(0.3, 0.29, 0.3), "joint")
	var rod := PS1.material(Color(0.7, 0.7, 0.74), "metal", 0.2)
	var red := PS1.material(Color(0.6, 0.08, 0.06), "joint")
	var blk := PS1.material(Color(0.1, 0.1, 0.1), "joint")
	var ember := PS1.material(Color(1.0, 0.5, 0.15), "metal", 1.6)
	var down := -1.0
	var sz := 0.28
	match part:
		"head":
			down = 1.0
			sz = 0.2
		"reactor":
			down = 0.0
		"core":
			return
	if down != 0.0:
		PS1.part(stump, "box", Vector3(sz, 0.22, sz), Vector3(0, down * 0.12, 0), frame)
		PS1.part(stump, "cyl", Vector3(0.05, 0.3, 0), Vector3(0.06, down * 0.3, 0.04), rod)
		PS1.part(stump, "box", Vector3(sz * 0.8, 0.05, sz * 0.8), Vector3(0, down * 0.24, 0), ember)
		for i in 3:
			var c: ShaderMaterial = red if i % 2 == 0 else blk
			var cx := -0.08 + i * 0.08
			PS1.part(stump, "box", Vector3(0.035, 0.4 + i * 0.12, 0.035), Vector3(cx, down * (0.32 + i * 0.06), -0.05), c, Vector3(randf_range(-25, 25), 0, randf_range(-25, 25)))
	else:
		# réacteur arraché : logement béant dans le dos
		PS1.part(stump, "box", Vector3(0.7, 0.5, 0.1), Vector3(0, 0, 0.1), frame)
		PS1.part(stump, "box", Vector3(0.4, 0.25, 0.08), Vector3(0, 0, 0.05), ember)
		for i in 4:
			PS1.part(stump, "box", Vector3(0.035, 0.45, 0.035), Vector3(-0.25 + i * 0.16, -0.3, -0.05), red if i % 2 == 0 else blk, Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
