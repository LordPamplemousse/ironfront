class_name Projectile
extends Node3D
## Projectiles : acide (bio), éclair (élec), roquette (thermique), vrille (bio, spécial).

var game
var shooter: Mech
var target: Mech
var kind := ""
var vel := Vector3.ZERO
var grav := 0.0
var life := 2.0
var damage := 0.0
var homing := 0.0
var radius := 0.35
var trail_t := 0.0
var color := Color.WHITE


func setup(g, from: Mech, k: String, pos: Vector3, v: Vector3) -> void:
	game = g
	shooter = from
	add_to_group("projectile")
	target = from.target
	kind = k
	vel = v
	global_position = pos
	var mat: Material
	match kind:
		"acid":
			grav = 16.0
			damage = 70.0
			life = 2.5
			radius = 0.45
			color = Color(0.5, 1.0, 0.2)
			mat = PS1.material(color, "flesh", 1.6)
			PS1.part(self, "sphere", Vector3(0.32, 0.55, 0), Vector3.ZERO, mat)
		"bolt":
			damage = 46.0
			life = 0.7
			radius = 0.3
			color = Color(0.4, 0.95, 1.0)
			mat = PS1.fx_material(color)
			PS1.part(self, "box", Vector3(0.22, 0.22, 2.6), Vector3.ZERO, mat)
			PS1.part(self, "box", Vector3(0.3, 0.05, 0.9), Vector3.ZERO, mat, Vector3(0, 0, 45))
		"rocket":
			damage = 105.0
			life = 3.0
			homing = 1.3
			radius = 0.45
			color = Color(1.0, 0.5, 0.15)
			PS1.part(self, "box", Vector3(0.28, 0.28, 0.9), Vector3.ZERO, PS1.material(Color(0.5, 0.45, 0.4), "metal"))
			PS1.part(self, "prism", Vector3(0.28, 0.35, 0.28), Vector3(0, 0, 0.6), PS1.material(Color(0.9, 0.2, 0.1), "metal"), Vector3(90, 0, 0))
			PS1.part(self, "box", Vector3(0.2, 0.2, 0.3), Vector3(0, 0, -0.55), PS1.fx_material(color))
		"hook":
			damage = 30.0
			life = 0.45
			radius = 0.6
			color = Color(0.85, 0.45, 0.5)
			PS1.part(self, "prism", Vector3(0.5, 0.7, 0.3), Vector3.ZERO, PS1.material(color, "flesh", 0.4), Vector3(90, 0, 0))
	_orient()


func _orient() -> void:
	if vel.length() > 0.01:
		look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
		rotate_object_local(Vector3.UP, PI) # le modèle pointe vers +Z


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_explode(global_position, false)
		return
	if homing > 0.0 and is_instance_valid(target) and not target.dead:
		var want := (target.hurt_center() - global_position).normalized() * vel.length()
		vel = vel.lerp(want, clampf(homing * delta, 0.0, 1.0))
	vel.y -= grav * delta
	var from := global_position
	var to := from + vel * delta
	# Mur / sol
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	# Mecha ennemi
	if is_instance_valid(target) and target.capsule_hit(to, radius):
		_hit_mech(to)
		return
	if hit:
		_explode(hit.position, false)
		return
	global_position = to
	_orient()
	trail_t -= delta
	if trail_t <= 0.0:
		trail_t = 0.03
		match kind:
			"rocket":
				game.fx.burst(global_position - vel.normalized() * 0.5, Color(1, 0.6, 0.2), 1, 1.5, 0.35, 0.25)
				game.fx.burst(global_position - vel.normalized() * 0.6, Color(0.3, 0.25, 0.25), 1, 1.0, 0.45, 0.5, false)
			"acid":
				game.fx.burst(global_position, color, 1, 1.0, 0.18, 0.3)
			"hook":
				game.fx.burst(global_position, Color(0.7, 0.3, 0.35), 1, 0.3, 0.2, 0.2, false)


func _hit_mech(at: Vector3) -> void:
	var dir := vel.normalized()
	match kind:
		"acid":
			if target.take_hit(damage, dir * 6.0 + Vector3.UP * 2.0, 0.15, shooter):
				target.poison = 3.0
				game.hitstop(0.05)
			game.sfx.play("acid", at)
		"bolt":
			if target.take_hit(damage, dir * 7.0 + Vector3.UP * 2.0, 0.18, shooter):
				game.hitstop(0.05)
			game.sfx.play("zap", at)
		"rocket":
			_explode(at, true)
			return
		"hook":
			if target.take_hit(damage, Vector3.ZERO, 0.65, shooter):
				var pull := shooter.global_position - target.global_position
				pull.y = 0
				target.velocity = pull.normalized() * minf(32.0, pull.length() * 2.6) + Vector3.UP * 6.0
				game.fx.burst(at, Color(0.9, 0.3, 0.3), 14, 6.0, 0.25, 0.5)
			game.sfx.play("hook", at)
	game.fx.burst(at, color, 10, 7.0, 0.22, 0.35)
	queue_free()


func _explode(at: Vector3, direct: bool) -> void:
	match kind:
		"rocket":
			var mult: float = shooter.heat_mult() if is_instance_valid(shooter) else 1.0
			if is_instance_valid(target):
				var d := target.hurt_center().distance_to(at)
				if direct or d < 3.8:
					var k := 1.0 if direct else clampf(1.0 - d / 3.8, 0.3, 1.0)
					var push := (target.global_position - at)
					push.y = 0
					if target.take_hit(damage * mult * k, push.normalized() * 14.0 * k + Vector3.UP * 9.0 * k, 0.35 * k, shooter):
						target.burn = 2.0
			game.fx.explosion(at, 3.8, Color(1.0, 0.45, 0.1))
			game.sfx.play("boom", at)
			game.shake_at(at, 0.9)
			game.hitstop(0.06)
		"acid":
			game.fx.burst(at, color, 8, 4.0, 0.2, 0.4)
			game.sfx.play("acid", at, -8.0)
		"bolt":
			game.fx.burst(at, color, 4, 5.0, 0.12, 0.15)
		"hook":
			pass
	queue_free()
