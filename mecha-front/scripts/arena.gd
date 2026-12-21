class_name Arena
extends Node3D
## Arène « Fonderie 7 » : plateformes, rampes, piliers et couverts,
## de quoi sauter, glisser et rebondir sur les murs.

const SIZE := 72.0
var spawns := [Vector3(0, 1, 24), Vector3(0, 1, -24)]
## Collisions du décor pour la simulation des mechas : boîtes orientées
## [transform, demi-tailles, rayon englobant]. Les rayons (tirs, visée) utilisent
## toujours les StaticBody de Godot, qui ne bougent jamais.
var boxes := []


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.08, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.environment = e
	add_child(env)

	var floor_mat := PS1.material(Color(0.5, 0.46, 0.5), "floor", 0.0, 24.0)
	var wall_mat := PS1.material(Color(0.45, 0.38, 0.42), "concrete", 0.0, 3.0)
	var metal := PS1.material(Color(0.55, 0.52, 0.5), "panel", 0.0, 2.0)
	var rust := PS1.material(Color(0.6, 0.35, 0.22), "metal", 0.0, 2.0)
	var hazard := PS1.material(Color(1.0, 0.75, 0.1), "hazard", 0.0, 4.0)
	var lamp := PS1.material(Color(1.0, 0.55, 0.25), "metal", 1.5)
	var lamp2 := PS1.material(Color(0.3, 0.8, 1.0), "metal", 1.5)

	# Sol subdivisé (limite la déformation des textures affines)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 12
	pm.subdivide_depth = 12
	pm.material = floor_mat
	fl.mesh = pm
	add_child(fl)
	_collider(Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE))

	# Murs d'enceinte
	var h := 7.0
	var half := SIZE / 2.0
	for s in [-1, 1]:
		_block(Vector3(0, h / 2, s * (half + 0.5)), Vector3(SIZE + 2, h, 1), wall_mat)
		_block(Vector3(s * (half + 0.5), h / 2, 0), Vector3(1, h, SIZE + 2), wall_mat)
		# murs invisibles très hauts : impossible de sortir
		_collider(Vector3(0, 40, s * (half + 0.5)), Vector3(SIZE + 2, 80, 1))
		_collider(Vector3(s * (half + 0.5), 40, 0), Vector3(1, 80, SIZE + 2))
		_deco(Vector3(0, 0.4, s * (half - 0.3)), Vector3(SIZE, 0.8, 0.4), hazard)
		_deco(Vector3(s * (half - 0.3), 0.4, 0), Vector3(0.4, 0.8, SIZE), hazard)
		for i in range(-3, 4):
			_deco(Vector3(i * 10.0, 5.5, s * (half - 0.1)), Vector3(1.2, 0.5, 0.3), lamp)
			_deco(Vector3(s * (half - 0.1), 5.5, i * 10.0), Vector3(0.3, 0.5, 1.2), lamp)

	# Plateforme centrale + 2 rampes
	_block(Vector3(0, 1.25, 0), Vector3(10, 2.5, 10), metal)
	_deco(Vector3(0, 2.52, 0), Vector3(3, 0.05, 3), lamp2)
	_ramp(Vector3(0, 0.95, 9), Vector3(6, 0.6, 8.4), 18.0, 0.0, rust)
	_ramp(Vector3(0, 0.95, -9), Vector3(6, 0.6, 8.4), -18.0, 0.0, rust)

	# Passerelles hautes latérales + rampes
	for s in [-1, 1]:
		_block(Vector3(s * 25, 4.5, 0), Vector3(8, 1, 16), metal)
		_block(Vector3(s * 25, 2.0, 6), Vector3(1.2, 4, 1.2), rust)
		_block(Vector3(s * 25, 2.0, -6), Vector3(1.2, 4, 1.2), rust)
		_deco(Vector3(s * 21.1, 4.5, 0), Vector3(0.2, 0.6, 16), hazard)
		_ramp(Vector3(s * 25, 2.22, 14.5), Vector3(5, 0.6, 14), 21.0, 0.0, rust)

	# Piliers (saut mural)
	for x in [-14, 14]:
		for z in [-14, 14]:
			_block(Vector3(x, 5, z), Vector3(3.5, 10, 3.5), wall_mat)
			_deco(Vector3(x, 9.2, z), Vector3(3.7, 0.4, 3.7), lamp)

	# Couverts bas
	var covers := [
		[Vector3(-8, 0.8, 15), Vector3(5, 1.6, 1.2)], [Vector3(8, 0.8, -15), Vector3(5, 1.6, 1.2)],
		[Vector3(-26, 0.8, -20), Vector3(1.2, 1.6, 6)], [Vector3(30, 0.8, -20), Vector3(1.2, 1.6, 6)],
		[Vector3(-10, 0.8, -26), Vector3(4, 1.6, 1.2)], [Vector3(10, 0.8, 26), Vector3(4, 1.6, 1.2)],
	]
	for c in covers:
		_block(c[0], c[1], rust)
	# Caisses
	for p in [Vector3(-30, 1, 30), Vector3(30, 1, -30), Vector3(-31, 1, 27.5), Vector3(30, 3, -30)]:
		_block(p, Vector3(2, 2, 2), PS1.material(Color(0.5, 0.42, 0.3), "panel"))

	# Décor lointain dans le brouillard : tours de la fonderie
	var far := PS1.material(Color(0.3, 0.22, 0.28), "concrete", 0.0, 2.0)
	for i in 14:
		var a := i * TAU / 14.0
		var r := 58.0 + (i % 3) * 8.0
		var hh := 18.0 + (i * 7) % 15
		var mi := PS1.part(self, "box", Vector3(8, hh, 8), Vector3(cos(a) * r, hh / 2.0 - 2.0, sin(a) * r), far)
		mi.rotation.y = a
		PS1.part(self, "cyl", Vector3(1.2, 10, 1.5), Vector3(cos(a) * r, hh + 3.0, sin(a) * r), far)
		PS1.part(self, "box", Vector3(1.5, 0.6, 1.5), Vector3(cos(a) * r, hh + 8.2, sin(a) * r), lamp)


func _collider(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)
	sb.position = pos
	sb.rotation_degrees = rot
	boxes.append([sb.transform, size * 0.5, (size * 0.5).length()])


func _block(pos: Vector3, size: Vector3, mat: Material) -> void:
	PS1.part(self, "box", size, pos, mat)
	_collider(pos, size)


func _deco(pos: Vector3, size: Vector3, mat: Material) -> void:
	PS1.part(self, "box", size, pos, mat)


func _ramp(pos: Vector3, size: Vector3, rx: float, ry: float, mat: Material) -> void:
	PS1.part(self, "box", size, pos, mat, Vector3(rx, ry, 0))
	_collider(pos, size, Vector3(rx, ry, 0))
