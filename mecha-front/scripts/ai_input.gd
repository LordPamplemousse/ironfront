class_name AIInput
extends PlayerInput
## Pilote IA : straffe, garde sa distance préférée, esquive les tirs
## (dash, glissade, saut), enchaîne au corps à corps et place sa spéciale.

var me: Mech
var level := 0.6 # 0 = facile, 1 = difficile
var strafe := 1.0
var strafe_t := 0.0
var think_t := 0.0
var melee_t := 0.0
var jump_t := 1.0
var dodge_cd := 0.0
var want_move := Vector2.ZERO
var want_shoot := false
var ai_tap := false
var rl_plan := -1.0
var aim_err := Vector3.ZERO
var parry_cd := 0.0
var heavy_hold := 0.0 # durée de maintien du coup lourd (charge)
var guard_hold := 0.0
var sec_t := 0.0


func poll(delta: float) -> void:
	jump_pressed = false
	dash_pressed = false
	slide_pressed = false
	melee_pressed = false
	special_pressed = false
	parry_pressed = false
	heavy_pressed = false
	secondary_pressed = false
	reload_pressed = false
	slide_held = false
	jump_held = false
	heavy_hold -= delta
	guard_hold -= delta
	sec_t -= delta
	heavy_held = heavy_hold > 0.0
	parry_held = guard_hold > 0.0
	if me == null or not is_instance_valid(me.target):
		move = Vector2.ZERO
		shoot_held = false
		return
	var t := me.target
	var d := me.dist_to_target()
	# Recharge à l'abri de la distance quand le chargeur est presque vide
	if me.reload_t <= 0.0 and me.ammo <= 1 and me.ammo < me.data.mag and d > 16.0:
		reload_pressed = true
	# rechargement actif : l'IA tente sa chance quand la barre est dans la zone
	elif me.reload_t > 0.0 and not me.reload_tried:
		# une seule décision par rechargement : réussir, rater ou ne pas tenter
		if rl_plan < 0.0:
			rl_plan = randf()
		var rp: float = me.reload_progress()
		var mid := (Mech.RELOAD_WIN.x + Mech.RELOAD_WIN.y) * 0.5
		if rl_plan < 0.3 * level and absf(rp - mid) < 0.03:
			reload_pressed = true
		elif rl_plan > 0.85 and rp > 0.25 and rp < 0.3:
			reload_pressed = true
	if me.reload_t <= 0.0:
		rl_plan = -1.0
	# Visée : l'IA vise le corps de l'ennemi, avec une erreur qui dépend du niveau
	aim_err = aim_err.lerp(Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)) * lerpf(2.2, 0.5, level), delta * 3.0)
	aim_at = t.hurt_center() + t.velocity * lerpf(0.0, 0.08, level) + aim_err
	var pref: float = me.data.pref_range
	strafe_t -= delta
	think_t -= delta
	melee_t -= delta
	jump_t -= delta
	dodge_cd -= delta
	parry_cd -= delta

	if strafe_t <= 0.0 or me.is_on_wall():
		strafe = -strafe if randf() < 0.7 else strafe
		strafe_t = randf_range(0.7, 2.0)
		if me.is_on_wall() and randf() < 0.5:
			jump_pressed = true

	if think_t <= 0.0:
		think_t = lerpf(0.35, 0.1, level)
		var aggressive := t.stun_t > 0.0 or (me.id == "bio" and me.hp > me.max_hp * 0.4) or t.hp < t.max_hp * 0.2
		var goal := pref * (0.5 if aggressive else 1.0)
		var fwd := 0.0
		if d > goal + 2.5:
			fwd = -1.0
		elif d < goal - 2.5:
			fwd = 1.0
		want_move = Vector2(strafe * (0.4 if fwd < 0 and d > 20.0 else 1.0), fwd).normalized()
		# tir seulement si l'ennemi est visible
		var q := PhysicsRayQueryParameters3D.create(me.global_position + Vector3.UP * 1.8, t.hurt_center(), 1)
		var los := me.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		want_shoot = los and d < 45.0 and randf() < lerpf(0.55, 0.95, level)
		if me.id == "therm" and me.heat > 80.0 and randf() < level:
			want_shoot = false
		# Gros écart : on fonce au dash
		if d > pref + 12.0 and me.en > 55.0 and randf() < 0.3 * level:
			dash_pressed = true
			want_move = Vector2(0, -1)
		# Spéciale
		if me.special_cd <= 0.0 and los:
			match me.id:
				"bio":
					special_pressed = d < 8.0 and me.hp > me.max_hp * 0.35 and randf() < 0.5
				"elec":
					special_pressed = d < 8.5 and randf() < 0.6
				"therm":
					special_pressed = d < 8.0 and me.heat < 50.0 and randf() < 0.5
				"mil":
					special_pressed = d > 7.0 and d < 35.0 and randf() < 0.5
				"tank":
					special_pressed = d < 12.0 and randf() < 0.5
				"siege":
					special_pressed = d > 8.0 and d < 45.0 and randf() < 0.6
				"knight":
					special_pressed = d < 14.0 and randf() < 0.5
				"reaper":
					special_pressed = d < 9.0 and randf() < 0.5
				"spectre":
					special_pressed = d < 20.0 and randf() < 0.5
				"lancer", "warden":
					special_pressed = d > 8.0 and d < 40.0 and randf() < 0.5
				"hunter":
					special_pressed = d < 30.0 and randf() < 0.5
				"tesla":
					special_pressed = d < 8.0 and randf() < 0.6
				"breacher", "titan":
					special_pressed = d < 7.0 and randf() < 0.6
				"ronin":
					special_pressed = d < 6.5 and me.aim_on_target() and randf() < 0.7
		# Vanguard : lève le bouclier quand l'ennemi tire de loin
		if me.cls == "vanguard":
			# bouclier seulement quand l'adversaire vient de tirer et pas trop loin :
			# sinon il fonce (le bouclier ralentit)
			want_shoot = d > 6.0 and d < 22.0 and t.recoil > 0.3 and t.cls != "vanguard" and randf() < level * 0.8
		# Bras armé perdu : la lame secondaire s'utilise de près
		if me.lost.has("arm_r") or Mech.MELEE_WEAPON.has(me.cls):
			want_shoot = d < float(Mech.MELEE_WEAPON.get(me.cls, [0, 0, 3.0])[2]) + 1.5
	move = want_move
	shoot_held = want_shoot
	# arme de mêlée : un appui = un coup, l'IA relâche la gâchette une image sur deux
	if Mech.MELEE_WEAPON.has(me.cls) and not me.lost.has("arm_r") and want_shoot:
		ai_tap = not ai_tap
		shoot_held = ai_tap
	# Canon à charge (Lancer) : une charge commencée est tenue jusqu'au tir
	if me.cls == "lancer" and me.wcharge > 0.0:
		shoot_held = true
	if me.guarding:
		move = Vector2(strafe * 0.3, -0.5)

	# Corps à corps : léger, lourd, chargé, projection (contre la garde)
	var busy := me.state in ["heavy", "throw", "parry", "dashstrike"]
	if not busy and d < me.data.melee_range + 2.5 and melee_t <= 0.0:
		melee_t = lerpf(0.45, 0.18, level)
		var r := randf()
		var vs_guard := t.state == "parry" and t.state_t > 0.2
		if d < me.data.throw_range and (vs_guard and r < 0.6 * level or r < 0.12 + (0.1 if me.cls == "brawler" else 0.0)):
			melee_pressed = true
			heavy_pressed = true
			heavy_hold = 0.05
		elif vs_guard and r < 0.85 or r < 0.3:
			heavy_pressed = true
			heavy_hold = 0.05
			melee_t += 0.3
		else:
			melee_pressed = true
	elif not busy and t.stun_t > 0.35 and d < 10.0 and melee_t <= 0.0 and randf() < level:
		melee_t = 0.3
		if t.stun_t > 0.9 and randf() < 0.5:
			heavy_pressed = true # coup chargé sur un adversaire sonné
			heavy_hold = 0.9
		else:
			melee_pressed = true # punir à l'élan
	# Plongeon-écrasement depuis les airs
	if not me.is_on_floor() and d < 6.0 and me.global_position.y > t.global_position.y + 3.0 and randf() < 0.1:
		heavy_pressed = true
	# Bras ennemi ramassé : on le lui renvoie
	if me.held_part != "" and d < 26.0 and me.aim_on_target() and randf() < 0.3:
		secondary_pressed = true
	# Ennemi sans jambes à portée : exécution
	if t.legless() and not t.dead and d < 4.0 and not busy and randf() < 0.5 * level + 0.2:
		heavy_pressed = true
		melee_pressed = false
	# Arme secondaire
	if sec_t <= 0.0 and me.sec_cd <= 0.0 and not busy:
		sec_t = randf_range(0.3, 1.0)
		match me.data.secondary:
			"grapple": secondary_pressed = d > 7.0 and d < 26.0 and randf() < 0.5 * level + 0.2
			"grenade": secondary_pressed = d > 6.0 and d < 24.0 and randf() < 0.5 * level + 0.2
			"dashstrike": secondary_pressed = d < 9.0 and me.en > 40.0 and me.aim_on_target() and randf() < 0.6 * level + 0.1
			"ram": secondary_pressed = d > 3.0 and d < 11.0 and me.en > 40.0 and me.aim_on_target() and randf() < 0.5 * level + 0.1
			"mine": secondary_pressed = d < 9.0 and randf() < 0.6
			"smoke": secondary_pressed = d < 8.0 and randf() < 0.5 * level + 0.1
			"chain": secondary_pressed = d > 7.0 and d < 26.0 and randf() < 0.5 * level + 0.2
			"blink": secondary_pressed = d < 8.0 and me.en > 40.0 and randf() < 0.4 * level + 0.1
			"drone": secondary_pressed = d < 30.0 and randf() < 0.5
			"magnet": secondary_pressed = d > 4.0 and d < 11.0 and randf() < 0.5 * level + 0.2
			"wall": secondary_pressed = d > 8.0 and t.recoil > 0.3 and randf() < 0.6 * level + 0.1
			"repair": secondary_pressed = me.hp < me.max_hp * 0.6 and randf() < 0.6
			"shadow": secondary_pressed = d > 6.0 and d < 20.0 and me.en > 40.0 and randf() < 0.4 * level + 0.1
			"leap": secondary_pressed = d > 6.0 and d < 18.0 and me.en > 40.0 and randf() < 0.4 * level + 0.1
			"rail": secondary_pressed = d > 8.0 and d < 40.0 and me.aim_on_target() and randf() < 0.5 * level + 0.2
			"counter": secondary_pressed = d < 6.0 and (t.state in ["melee", "heavy", "dashstrike", "ram"] or randf() < 0.3) and randf() < 0.6 * level + 0.2

	# Esquive des projectiles et des attaques
	if dodge_cd <= 0.0:
		var danger := false
		for p in me.get_tree().get_nodes_in_group("projectile"):
			if p.shooter == t:
				var to_me: Vector3 = me.hurt_center() - p.global_position
				if to_me.length() < 10.0 + p.vel.length() * 0.12 and p.vel.normalized().dot(to_me.normalized()) > 0.85:
					danger = true
					break
		if t.state in ["melee", "slam"] and d < 6.0:
			danger = true
			# parade parfaite : il faut le bon timing, l'IA difficile y arrive souvent
			if parry_cd <= 0.0 and t.state_t < 0.08 and randf() < lerpf(0.1, 0.55, level):
				parry_pressed = true
				parry_cd = 1.0
				danger = false
			elif parry_cd <= 0.0 and t.state in ["melee", "slam"] and me.en > 35.0 and randf() < lerpf(0.1, 0.35, level):
				# garde : on encaisse une partie du combo
				parry_pressed = true
				guard_hold = randf_range(0.4, 0.9)
				parry_held = true
				parry_cd = 1.4
				danger = false
		if t.state == "heavy" and t.heavy_strike < 0.0 and d < 7.0:
			danger = true # un coup lourd ne se garde pas : on esquive
		if t.state == "throw" and not t.throw_ok and d < 5.0:
			danger = true
		if danger and not parry_pressed:
			dodge_cd = lerpf(0.9, 0.3, level)
			if randf() < lerpf(0.25, 0.8, level):
				var r := randf()
				if r < 0.5 and me.can_dash() and me.en > me.dash_cost():
					move = Vector2(strafe, 0.3 if d < 6.0 else 0.0)
					dash_pressed = true
				elif r < 0.75 and me.is_on_floor():
					move = Vector2(strafe, 0)
					slide_pressed = true
					slide_held = true
				else:
					jump_pressed = true
	# Sauts « nerveux » aléatoires
	if jump_t <= 0.0:
		jump_t = randf_range(1.0, 3.5)
		jump_pressed = true
	if not me.is_on_floor() and me.velocity.y < 0.0 and randf() < 0.02:
		jump_pressed = true
	jump_held = jump_pressed
	# Adversaire en hauteur : on monte (tremplin le plus proche, sauts, propulseurs)
	var dy := t.global_position.y - me.global_position.y
	if dy > 2.5 and not parry_pressed:
		var flat_t := Vector3(t.global_position.x - me.global_position.x, 0, t.global_position.z - me.global_position.z)
		var ar = me.game.arena if me.game else null
		var goal_p := Vector3.INF
		if ar and flat_t.length() < 30.0:
			var best := 1e9
			for pd in ar.pads:
				var pp: Vector3 = pd[0]
				var dd := Vector3(pp.x - me.global_position.x, 0, pp.z - me.global_position.z).length()
				if dd < best and dd < 40.0 and absf(pp.y - me.global_position.y) < 2.0:
					best = dd
					goal_p = pp
		if goal_p != Vector3.INF:
			var dir := Vector3(goal_p.x - me.global_position.x, 0, goal_p.z - me.global_position.z).normalized()
			var fw: Vector3 = me.aim_flat()
			var rt := fw.cross(Vector3.UP)
			move = Vector2(dir.dot(rt), -dir.dot(fw)).limit_length(1.0)
		if flat_t.length() < 12.0 or me.is_on_wall():
			if me.is_on_floor():
				jump_pressed = randf() < 0.3
			elif me.velocity.y < 1.0:
				jump_pressed = randf() < 0.15
			jump_held = true
	if parry_pressed:
		parry_held = true
	heavy_held = heavy_held or heavy_pressed
	if me.state == "slide":
		slide_held = randf() < 0.8
	_edge_guard()


## Arène au-dessus du vide : ne pas foncer dans le gouffre.
func _edge_guard() -> void:
	var ar: Arena = me.game.arena
	if ar == null or not ar.void_fall:
		return
	var p := me.global_position
	var dir := me.wish_dir()
	var on := me.is_on_floor()
	var unsafe := dir.length() > 0.1 and not ar.floor_at(p + dir.normalized() * 4.0)
	var falling := not on and not ar.floor_at(p) and me.velocity.y < 2.0
	if unsafe or falling:
		# repli vers le centre de l'arène
		var home := -Vector3(p.x, 0, p.z)
		if home.length() > 0.1:
			home = home.normalized()
			var fwd := me.aim_flat()
			var right := fwd.cross(Vector3.UP)
			move = Vector2(home.dot(right), -home.dot(fwd))
		if dash_pressed and not ar.floor_at(p + me.wish_dir() * 8.0):
			dash_pressed = false
		slide_pressed = false
		if falling:
			jump_held = true
			if me.velocity.y < -2.0 and me.can_dash():
				dash_pressed = true
