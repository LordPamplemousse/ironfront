class_name PartPickup
extends Node3D
## Bras arraché tombé au sol. Son propriétaire le remonte en passant dessus ;
## un adversaire le ramasse et peut le lancer (ARME 2).
## Trajectoire calculée dans la simulation (déterministe, jeu en ligne).

var game
var from: Mech
var part := ""
var mesh: Node3D
var vel := Vector3.ZERO
var landed := false
var life := 10.0
var spin := Vector3.ZERO


func setup(g, m: Mech, p: String, node: Node3D, pos: Vector3, v: Vector3) -> void:
	game = g
	from = m
	part = p
	mesh = node
	vel = v
	add_to_group("debris")
	add_to_group("pickup")
	global_position = pos
	add_child(node)
	node.transform = Transform3D.IDENTITY
	spin = Vector3(game.rng.randf_range(-9, 9), game.rng.randf_range(-9, 9), game.rng.randf_range(-9, 9))


func _physics_process(delta: float) -> void:
	# détruit pendant une image précédente de la simulation : il n'agit plus
	# (sinon, quand plusieurs pas tournent dans une même image affichée, il
	# continue d'agir et le jeu en ligne se désynchronise)
	if is_queued_for_deletion() or game.frozen():
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if not landed:
		vel.y -= 30.0 * delta
		var to := global_position + vel * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, to + Vector3.DOWN * 0.3, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and vel.y <= 0.0:
			global_position = hit.position + Vector3.UP * 0.35
			landed = true
			rotation = Vector3(0, rotation.y, PI * 0.5)
			game.sfx.play("land", global_position, -4.0)
			game.fx.burst(global_position, Color(0.55, 0.52, 0.48), 8, 4.0, 0.3, 0.4, false)
		else:
			global_position = to
			rotation += spin * delta
		if global_position.y < -30.0:
			queue_free()
		return
	# au sol : on le ramasse en passant dessus
	for m: Mech in game.mechs:
		if m.dead:
			continue
		var d := Vector2(m.global_position.x - global_position.x, m.global_position.z - global_position.z).length()
		if d > 2.4:
			continue
		if m == from and m.lost.has(part):
			remove_child(mesh)
			m.reattach(part, mesh)
			queue_free()
			return
		if m != from and m.held_part == "":
			m.held_part = part
			game.sfx.play("clack", global_position, 4.0)
			game.fx.burst(global_position, Color(1, 0.9, 0.5), 10, 4.0, 0.2, 0.3)
			game.part_event(m, "pickup")
			queue_free()
			return


func _process(_delta: float) -> void:
	# repère lumineux : le bras est récupérable
	if landed and Engine.get_process_frames() % 6 == 0:
		game.fx.burst(global_position + Vector3.UP * 0.4, Color(1, 0.85, 0.3), 1, 1.5, 0.15, 0.4)
