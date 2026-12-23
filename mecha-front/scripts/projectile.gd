class_name Projectile
extends Node3D
## Projectiles : balle (fusil, mitrailleuse), rail (railgun), obus de mortier.
## Couleur et effet selon la famille du tireur (poison, brouillage, brûlure).

var game
var shooter: Mech
var target: Mech
var kind := ""
var vel := Vector3.ZERO
var grav := 0.0
var life := 2.0
var damage := 0.0
var radius := 0.3
var splash := 0.0
var knock := 4.0
var stun := 0.08
var effect := 1.0
var trail_t := 0.0
var color := Color.WHITE
var landed := false
var armed_t := 0.0


func setup(g, from: Mech, k: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	game = g
	shooter = from
	add_to_group("projectile")
	target = from.target
	kind = k
	vel = v
	damage = dmg
	global_position = pos
	color = from.data.glow
	var fx_mat := PS1.fx_material(color)
	match kind:
		"bullet":
			life = 1.0
			radius = 0.3
			PS1.part(self, "box", Vector3(0.16, 0.16, 1.0), Vector3.ZERO, fx_mat)
			effect = 0.35
		"slug":
			# gros calibre : traceur épais, impact lourd
			life = 1.0
			radius = 0.38
			knock = 6.0
			stun = 0.12
			PS1.part(self, "box", Vector3(0.3, 0.3, 1.5), Vector3.ZERO, fx_mat)
			effect = 0.35
		"shell":
			# obus de canon : gros, explose à l'impact
			life = 1.4
			grav = 3.0
			radius = 0.5
			splash = 2.8
			knock = 14.0
			stun = 0.45
			PS1.part(self, "box", Vector3(0.45, 0.45, 1.1), Vector3.ZERO, PS1.material(Color(0.35, 0.32, 0.3), "metal"))
			PS1.part(self, "box", Vector3(0.3, 0.3, 0.4), Vector3(0, 0, -0.6), fx_mat)
			effect = 1.0
		"mine":
			grav = 26.0
			life = 20.0
			radius = 0.4
			splash = 4.0
			knock = 14.0
			stun = 0.6
			PS1.part(self, "cyl", Vector3(0.45, 0.15, 0), Vector3.ZERO, PS1.material(Color(0.3, 0.32, 0.28), "metal"))
			PS1.part(self, "box", Vector3(0.15, 0.08, 0.15), Vector3(0, 0.1, 0), fx_mat)
			effect = 1.0
		"pellet":
			life = 0.32
			radius = 0.3
			knock = 3.5
			stun = 0.06
			PS1.part(self, "box", Vector3(0.12, 0.12, 0.6), Vector3.ZERO, fx_mat)
			effect = 0.15
		"hook":
			life = 0.38
			radius = 0.55
			knock = 0.0
			stun = 0.55
			# crochet à trois griffes, bien visible
			var hm := PS1.material(Color(0.75, 0.75, 0.8), "metal")
			PS1.part(self, "box", Vector3(0.45, 0.45, 0.8), Vector3.ZERO, hm)
			for kk in 3:
				var an := kk * TAU / 3.0
				PS1.part(self, "box", Vector3(0.14, 0.14, 0.7), Vector3(cos(an) * 0.35, sin(an) * 0.35, 0.45), hm, Vector3(sin(an) * 35.0, -cos(an) * 35.0, 0))
			PS1.part(self, "prism", Vector3(0.5, 0.4, 0.3), Vector3(0, 0, 0.55), fx_mat, Vector3(90, 0, 0))
			effect = 0.0
		"grenade":
			grav = 26.0
			life = 1.5
			radius = 0.45
			splash = 4.5
			knock = 12.0
			stun = 0.5
			PS1.part(self, "sphere", Vector3(0.25, 0.5, 0), Vector3.ZERO, PS1.material(Color(0.25, 0.3, 0.2), "metal"))
			PS1.part(self, "box", Vector3(0.12, 0.12, 0.12), Vector3(0, 0.25, 0), fx_mat)
			effect = 1.0
		"heavy_bullet":
			life = 1.0
			radius = 0.25
			knock = 1.5
			stun = 0.0
			PS1.part(self, "box", Vector3(0.12, 0.12, 0.9), Vector3.ZERO, fx_mat)
			effect = 0.12
		"rail":
			life = 0.6
			radius = 0.45
			knock = 16.0
			stun = 0.45
			# obus perforant : gros traceur orange à cœur blanc
			color = Color(1, 0.6, 0.2)
			PS1.part(self, "box", Vector3(0.26, 0.26, 2.2), Vector3.ZERO, PS1.fx_material(Color(1, 0.55, 0.15)))
			PS1.part(self, "box", Vector3(0.12, 0.12, 2.6), Vector3.ZERO, PS1.fx_material(Color(1, 0.95, 0.7)))
			effect = 1.5
		"missile":
			# missile guidé : vire vers sa cible
			life = 2.6
			radius = 0.45
			splash = 2.2
			knock = 8.0
			stun = 0.25
			PS1.part(self, "box", Vector3(0.22, 0.22, 0.9), Vector3.ZERO, PS1.material(Color(0.6, 0.6, 0.62), "metal"))
			PS1.part(self, "box", Vector3(0.16, 0.16, 0.3), Vector3(0, 0, -0.55), fx_mat)
			effect = 0.6
		"plasma":
			# orbe lent : explose et ralentit
			life = 2.0
			radius = 0.7
			splash = 3.0
			knock = 5.0
			stun = 0.2
			# obus incendiaire : douille d'acier, ogive rouge, traînée de feu
			color = Color(1, 0.45, 0.1)
			PS1.part(self, "box", Vector3(0.36, 0.36, 0.9), Vector3.ZERO, PS1.material(Color(0.45, 0.45, 0.47), "metal"))
			PS1.part(self, "box", Vector3(0.28, 0.28, 0.3), Vector3(0, 0, 0.55), PS1.material(Color(0.7, 0.15, 0.08), "metal"))
			PS1.part(self, "box", Vector3(0.3, 0.3, 0.5), Vector3(0, 0, -0.7), PS1.fx_material(Color(1, 0.5, 0.1)))
			effect = 0.5
		"kunai":
			life = 0.7
			radius = 0.35
			knock = 2.0
			stun = 0.1
			PS1.part(self, "prism", Vector3(0.18, 0.7, 0.06), Vector3.ZERO, PS1.material(Color(0.85, 0.85, 0.9), "metal"), Vector3(90, 0, 0))
			effect = 0.2
		"nail":
			# clou lourd : cloue sur place
			life = 0.5
			radius = 0.35
			knock = 1.0
			stun = 0.18
			PS1.part(self, "box", Vector3(0.1, 0.1, 1.2), Vector3.ZERO, PS1.material(Color(0.7, 0.7, 0.72), "metal"))
			PS1.part(self, "box", Vector3(0.22, 0.22, 0.08), Vector3(0, 0, -0.6), fx_mat)
			effect = 0.2
		"flak":
			# éclat de flak : courte portée, éclate en zone
			life = 0.42
			radius = 0.4
			splash = 2.4
			knock = 9.0
			stun = 0.25
			PS1.part(self, "box", Vector3(0.3, 0.3, 0.6), Vector3.ZERO, fx_mat)
			effect = 0.5
		"scrap":
			# bras arraché lancé : lourd, tournoie
			grav = 14.0
			life = 2.0
			radius = 0.6
			splash = 1.8
			knock = 14.0
			stun = 0.55
			var gm := PS1.material(Color(0.4, 0.38, 0.36), "metal")
			PS1.part(self, "box", Vector3(0.45, 1.4, 0.45), Vector3.ZERO, gm)
			PS1.part(self, "box", Vector3(0.6, 0.5, 0.6), Vector3(0, 0.6, 0), gm)
			effect = 0.0
		"chain":
			life = 0.45
			radius = 0.55
			knock = 0.0
			stun = 0.35
			var cm := PS1.material(Color(0.5, 0.5, 0.55), "metal")
			PS1.part(self, "box", Vector3(0.4, 0.4, 0.7), Vector3.ZERO, cm)
			PS1.part(self, "prism", Vector3(0.8, 0.55, 0.3), Vector3(0, 0, 0.5), fx_mat, Vector3(90, 0, 0))
			effect = 0.0
		"mortar":
			grav = 30.0
			life = 4.0
			radius = 0.5
			splash = 4.4
			knock = 10.0
			stun = 0.3
			PS1.part(self, "sphere", Vector3(0.3, 0.6, 0), Vector3.ZERO, PS1.material(Color(0.3, 0.28, 0.3), "metal"))
			PS1.part(self, "box", Vector3(0.2, 0.2, 0.3), Vector3(0, 0, -0.35), fx_mat)
			effect = 1.0
	_orient()
	_cable_start()


func _orient() -> void:
	if vel.length() > 0.01:
		look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
		rotate_object_local(Vector3.UP, PI) # le modèle pointe vers +Z


## Chaîne visible entre le bras et le crochet tant qu'il vole.
func _cable_start() -> void:
	if not kind in ["hook", "chain"] or not is_instance_valid(shooter):
		return
	var sh: WeakRef = weakref(shooter)
	var me: WeakRef = weakref(self)
	game.fx.tether(func(): return sh.get_ref().muzzle() if sh.get_ref() else Vector3.INF,
		func(): return me.get_ref().global_position if me.get_ref() and not me.get_ref().is_queued_for_deletion() else Vector3.INF,
		2.0)


## Après la prise : la chaîne reste tendue pendant que la proie est tirée.
func _cable_pull(prey: Node3D, life: float) -> void:
	var sh: WeakRef = weakref(shooter)
	var pr: WeakRef = weakref(prey)
	game.fx.tether(func(): return sh.get_ref().muzzle() if sh.get_ref() and not sh.get_ref().dead else Vector3.INF,
		func(): return pr.get_ref().hurt_center() if pr.get_ref() and not pr.get_ref().dead else Vector3.INF,
		life)


func _physics_process(delta: float) -> void:
	# détruit pendant une image précédente de la simulation : il n'agit plus
	# (sinon, quand plusieurs pas tournent dans une même image affichée, il
	# continue d'agir et le jeu en ligne se désynchronise)
	if is_queued_for_deletion() or game.frozen():
		return
	life -= delta
	if life <= 0.0:
		_end(global_position)
		return
	if kind == "mine" and landed:
		# mine posée : s'arme, puis explose si l'ennemi passe à côté
		armed_t += delta
		if armed_t > 0.6:
			for m: Mech in _foes():
				if m.global_position.distance_to(global_position) < 2.8:
					_end(global_position, false)
					return
		if armed_t > 0.6 and int(armed_t * 3.0) % 2 == 0 and trail_t <= 0.0:
			trail_t = 0.4
			game.fx.burst(global_position + Vector3.UP * 0.15, color, 1, 0.3, 0.12, 0.2)
		trail_t -= delta
		return
	vel.y -= grav * delta
	if kind == "missile" and is_instance_valid(target) and not target.dead and life < 2.45:
		# guidage : vire vers la cible à vitesse de rotation limitée
		var want := (target.hurt_center() - global_position).normalized() * vel.length()
		vel = vel.lerp(want, clampf(delta * 4.0, 0.0, 1.0)).normalized() * vel.length()
		_orient()
	var from := global_position
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	# test du mecha sur plusieurs points (le rail va très vite)
	# tous les mechas ennemis peuvent être touchés (mêlée générale à 3 ou 4)
	var foes := _foes()
	# un mur touché pendant ce pas arrête la balle : on ne teste les mechas
	# que jusqu'au point d'impact sur le mur
	var stop := to
	if hit:
		stop = hit.position
	if not foes.is_empty():
		var steps := maxi(1, int(from.distance_to(stop) / 0.6))
		for i in range(1, steps + 1):
			var p := from.lerp(stop, float(i) / steps)
			for m: Mech in foes:
				if m.capsule_hit(p, radius):
					target = m
					_hit_mech(p)
					return
	if hit:
		if kind == "mine":
			# la mine se pose au lieu d'exploser
			global_position = hit.position + Vector3.UP * 0.08
			vel = Vector3.ZERO
			landed = true
			rotation = Vector3.ZERO
			return
		_end(hit.position)
		return
	global_position = to
	_orient()
	trail_t -= delta
	if trail_t <= 0.0:
		trail_t = 0.03
		if kind in ["missile", "plasma"]:
			game.fx.burst(global_position, color, 1, 1.0, 0.3 if kind == "plasma" else 0.2, 0.25)
			if kind == "missile":
				game.fx.burst(global_position, Color(0.4, 0.38, 0.36), 1, 0.5, 0.35, 0.5, false)
		if kind in ["mortar", "grenade", "shell"]:
			game.fx.burst(global_position, color, 1, 1.0, 0.25, 0.3)
			game.fx.burst(global_position, Color(0.3, 0.27, 0.28), 1, 0.6, 0.4, 0.6, false)
		elif kind == "rail":
			game.fx.burst(global_position, color, 2, 1.5, 0.2, 0.25)


## Mechas que ce projectile peut toucher : tous sauf le tireur.
func _foes() -> Array:
	var out := []
	for m in game.mechs:
		if is_instance_valid(m) and m != shooter and not m.dead and not (is_instance_valid(shooter) and m.team == shooter.team):
			out.append(m)
	return out


func _hit_mech(at: Vector3) -> void:
	if splash > 0.0:
		_end(at, true)
		return
	var dir := vel.normalized()
	# Parade parfaite : le projectile est renvoyé à l'envoyeur
	if target.parry_state(shooter) == 1:
		target.perfect_parry(shooter, at)
		var back := (shooter.hurt_center() - global_position).normalized()
		var sp := vel.length()
		vel = back * sp
		var old := shooter
		shooter = target
		target = old
		global_position = at + back * 1.0
		return
	if kind == "chain":
		# Lance-chaîne : c'est le Reaper qui est tiré jusqu'à sa proie
		var pull2 := target.global_position - shooter.global_position
		pull2.y = 0
		shooter.velocity = pull2.normalized() * clampf(pull2.length() * 1.8, 14.0, 38.0) + Vector3.UP * 5.0
		if target.take_hit(damage * shooter.power_mult(), Vector3.ZERO, stun, shooter, at, dir, "hook"):
			game.hitstop(0.08)
			game.fx.flash(at, color, 2.0)
			game.sfx.play("clack", at, 3.0)
			_cable_pull(target, 0.45)
		queue_free()
		return
	if kind == "plasma" and is_instance_valid(target):
		target.dash_lock = maxf(target.dash_lock, 1.2) # le plasma colle : plus d'esquive un moment
	if kind == "hook":
		# Grappin : l'adversaire est tiré jusqu'au Brawler
		var pull := shooter.global_position - target.global_position
		pull.y = 0
		var pv := pull.normalized() * clampf(pull.length() * 1.6, 10.0, 34.0) + Vector3.UP * 6.0
		if target.take_hit(damage * shooter.power_mult(), pv, stun, shooter, at, dir, "hook"):
			game.hitstop(0.1)
			game.shake_at(at, 0.5)
			game.fx.flash(at, color, 2.0)
			game.sfx.play("clack", at, 3.0)
			_cable_pull(target, 0.6)
		queue_free()
		return
	var k := Vector3(dir.x, 0, dir.z).normalized() * knock + Vector3.UP * knock * 0.25
	if target.take_hit(damage * shooter.power_mult(), k, stun, shooter, at, dir):
		shooter.apply_effect(target, effect)
		game.fx.impact(at, dir, color, kind in ["rail", "slug"])
		if kind == "rail":
			game.hitstop(0.13)
			game.shake_at(at, 1.0)
			game.fx.flash(at, color, 3.0)
		elif kind == "pellet":
			game.hitstop(0.035)
			game.shake_at(at, 0.15)
		elif kind == "bullet":
			game.hitstop(0.045)
			game.shake_at(at, 0.25)
		elif kind == "slug":
			game.hitstop(0.09)
			game.shake_at(at, 0.55)
			game.fx.flash(at, Color(1, 0.85, 0.5), 2.0)
			game.sfx.play("hit_big", at, -4.0)
		game.fx.burst(at, Color(1, 0.95, 0.7), 5, 9.0, 0.12, 0.18)
	game.sfx.play("hit" if kind != "heavy_bullet" else "zap", at, -4.0 if kind == "heavy_bullet" else 0.0)
	game.fx.burst(at, color, 10 if kind == "rail" else 5, 8.0, 0.2, 0.3)
	game.fx.burst(at, Color(1, 1, 0.8), 3, 10.0, 0.12, 0.15)
	queue_free()


func _end(at: Vector3, direct := false) -> void:
	if splash > 0.0:
		for m in _foes():
			var d: float = m.hurt_center().distance_to(at)
			var dh: bool = direct and m == target
			if not dh and d < splash:
				# pas de dégâts d'explosion à travers un mur
				var lq := PhysicsRayQueryParameters3D.create(at + (m.hurt_center() - at).normalized() * 0.3, m.hurt_center(), 1)
				if not get_world_3d().direct_space_state.intersect_ray(lq).is_empty():
					continue
			if dh or d < splash:
				var k := 1.0 if dh else clampf(1.0 - d / splash, 0.35, 1.0)
				var push: Vector3 = m.global_position - at
				push.y = 0
				if m.take_hit(damage * shooter.power_mult() * k, push.normalized() * knock * k + Vector3.UP * 8.0 * k, stun * k, shooter, at, Vector3.DOWN):
					shooter.apply_effect(m, effect)
		game.fx.explosion(at, splash, color)
		game.sfx.play("boom", at)
		game.shake_at(at, 0.7)
	else:
		game.fx.burst(at, color, 4, 5.0, 0.15, 0.2)
		game.fx.burst(at, Color(0.5, 0.45, 0.4), 3, 3.0, 0.2, 0.3, false)
	queue_free()
