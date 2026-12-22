class_name Drone
extends Node3D
## Drone d'attaque (classe Recon) : fonce sur l'ennemi, tourne autour
## et le mitraille d'arcs pendant quelques secondes.

var game
var shooter: Mech
var target: Mech
var life := 5.0
var zap_t := 0.6
var angle := 0.0
var vel := Vector3.ZERO
var damage := 11.0


func setup(g, from: Mech, pos: Vector3) -> void:
	game = g
	shooter = from
	target = from.target
	add_to_group("drone")
	global_position = pos
	angle = g.rng.randf() * TAU
	vel = Vector3.UP * 8.0 + from.to_target_flat() * 10.0
	var body := PS1.material(Color(0.7, 0.7, 0.75), "metal")
	var glow := PS1.fx_material(from.data.glow)
	PS1.part(self, "box", Vector3(0.6, 0.2, 0.6), Vector3.ZERO, body)
	for x in [-0.4, 0.4]:
		PS1.part(self, "cyl", Vector3(0.22, 0.04, 0), Vector3(x, 0.12, 0), glow)
	PS1.part(self, "box", Vector3(0.15, 0.15, 0.15), Vector3(0, -0.15, 0), glow)


func _physics_process(delta: float) -> void:
	# détruit pendant une image précédente de la simulation : il n'agit plus
	# (sinon, quand plusieurs pas tournent dans une même image affichée, il
	# continue d'agir et le jeu en ligne se désynchronise)
	if is_queued_for_deletion() or game.frozen():
		return
	life -= delta
	if life <= 0.0 or not is_instance_valid(target) or target.dead:
		game.fx.burst(global_position, Color(0.6, 0.6, 0.6), 6, 4.0, 0.2, 0.4, false)
		queue_free()
		return
	angle += delta * 2.2
	var goal := target.global_position + Vector3(cos(angle) * 3.5, 3.4 + sin(angle * 2.0) * 0.5, sin(angle) * 3.5)
	vel = vel.lerp((goal - global_position) * 3.0, clampf(4.0 * delta, 0.0, 1.0))
	global_position += vel * delta
	rotation.y += delta * 6.0
	zap_t -= delta
	if zap_t <= 0.0 and global_position.distance_to(target.global_position) < 7.0:
		zap_t = 0.4
		var hp := target.hurt_center() + Vector3(game.rng.randf_range(-0.6, 0.6), game.rng.randf_range(-0.8, 1.0), game.rng.randf_range(-0.6, 0.6))
		game.fx.arc(global_position, hp, shooter.data.glow)
		if target.take_hit(damage * shooter.power_mult(), Vector3.ZERO, 0.0, shooter, hp, (hp - global_position).normalized()):
			shooter.apply_effect(target, 0.3)
		game.sfx.play("zap", hp, -6.0)
