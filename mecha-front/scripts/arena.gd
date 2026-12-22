class_name Arena
extends Node3D
## Arène « Fonderie 7 », pensée pour exploiter les capacités des mechas :
## - au centre, le Creuset : plateforme surélevée, 4 accès ;
## - à l'ouest, la Forge : forêt de piliers et de caisses, combat rapproché,
##   sauts muraux (Blade, Brawler, Striker) ;
## - à l'est, le Canal : longue allée dégagée sous une passerelle haute,
##   lignes de tir (Gunner, Hybrid, tir rail) ;
## - 4 tours hautes avec plateformes, atteintes par des tremplins :
##   positions d'artillerie et chutes d'écrasement ;
## - couverts bas près des départs : les mortiers passent par-dessus.

const SIZE := 96.0
var spawns := [Vector3(0, 1, 38), Vector3(0, 1, -38)]
## Départs à 3 ou 4 : les quatre coins de l'arène.
var spawns4 := [Vector3(-34, 1, 34), Vector3(34, 1, -34), Vector3(34, 1, 34), Vector3(-34, 1, -34)]
## Collisions du décor pour la simulation des mechas : boîtes orientées
## [transform, demi-tailles, rayon englobant]. Les rayons (tirs, visée) utilisent
## toujours les StaticBody de Godot, qui ne bougent jamais.
var boxes := []
## Tremplins : [position, rayon, vitesse donnée au mecha]
var pads := []

var _m := {}


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.08, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.environment = e
	add_child(env)

	_m.floor = PS1.material(Color(0.5, 0.46, 0.5), "floor", 0.0, 32.0)
	_m.wall = PS1.material(Color(0.45, 0.38, 0.42), "concrete", 0.0, 3.0)
	_m.metal = PS1.material(Color(0.55, 0.52, 0.5), "panel", 0.0, 2.0)
	_m.rust = PS1.material(Color(0.6, 0.35, 0.22), "metal", 0.0, 2.0)
	_m.hazard = PS1.material(Color(1.0, 0.75, 0.1), "hazard", 0.0, 4.0)
	_m.lamp = PS1.material(Color(1.0, 0.55, 0.25), "metal", 1.5)
	_m.lamp2 = PS1.material(Color(0.3, 0.8, 1.0), "metal", 1.5)
	_m.crate = PS1.material(Color(0.5, 0.42, 0.3), "panel")
	_m.molten = PS1.material(Color(1.0, 0.45, 0.08), "metal", 2.2)
	_m.pad = PS1.material(Color(0.4, 1.0, 0.5), "metal", 1.8)

	_floor()
	_walls()
	_crucible()
	_forge(-1)
	_canal(1)
	_towers()
	_spawn_covers()
	_skyline()


func _floor() -> void:
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	pm.material = _m.floor
	fl.mesh = pm
	add_child(fl)
	_collider(Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE))
	# Bandes de guidage au sol (lisibilité des zones et de la vitesse)
	for z in range(-40, 41, 8):
		_deco(Vector3(0, 0.02, z), Vector3(2.0, 0.04, 0.35), _m.hazard)


func _walls() -> void:
	var h := 9.0
	var half := SIZE / 2.0
	for s in [-1, 1]:
		_block(Vector3(0, h / 2, s * (half + 0.5)), Vector3(SIZE + 2, h, 1), _m.wall)
		_block(Vector3(s * (half + 0.5), h / 2, 0), Vector3(1, h, SIZE + 2), _m.wall)
		# murs invisibles très hauts : impossible de sortir
		_collider(Vector3(0, 40, s * (half + 0.5)), Vector3(SIZE + 2, 80, 1))
		_collider(Vector3(s * (half + 0.5), 40, 0), Vector3(1, 80, SIZE + 2))
		_deco(Vector3(0, 0.4, s * (half - 0.3)), Vector3(SIZE, 0.8, 0.4), _m.hazard)
		_deco(Vector3(s * (half - 0.3), 0.4, 0), Vector3(0.4, 0.8, SIZE), _m.hazard)
		for i in range(-4, 5):
			_deco(Vector3(i * 10.0, 7.0, s * (half - 0.1)), Vector3(1.2, 0.5, 0.3), _m.lamp)
			_deco(Vector3(s * (half - 0.1), 7.0, i * 10.0), Vector3(0.3, 0.5, 1.2), _m.lamp)


## Le Creuset : plateforme centrale surélevée, rampes au nord et au sud,
## tremplins à l'est et à l'ouest, métal en fusion au centre.
func _crucible() -> void:
	_block(Vector3(0, 1.5, 0), Vector3(14, 3, 14), _m.metal)
	_deco(Vector3(0, 3.02, 0), Vector3(4, 0.05, 4), _m.molten)
	for s in [-1, 1]:
		_deco(Vector3(0, 3.02, s * 6.8), Vector3(14, 0.06, 0.4), _m.hazard)
		_ramp(Vector3(0, 1.3, s * 11.4), Vector3(7, 0.6, 9.5), s * 19.0, 0.0, _m.rust)
		_pad(Vector3(s * 9.5, 0.05, 0), 1.6, Vector3(-s * 5.0, 22.0, 0))
	# couverts en bordure du plateau : on peut s'y abriter des tirs
	for p in [Vector3(-5, 3.8, -5), Vector3(5, 3.8, 5)]:
		_block(p, Vector3(2.2, 1.6, 2.2), _m.rust)


## La Forge : piliers serrés et caisses — combat rapproché, sauts muraux.
func _forge(s: int) -> void:
	var x0 := 30.0 * s
	for ix in range(-1, 2):
		for iz in range(-2, 3):
			var p := Vector3(x0 + ix * 7.0, 0, iz * 7.0)
			if (ix + iz) % 2 == 0:
				_block(p + Vector3(0, 4.5, 0), Vector3(2.4, 9, 2.4), _m.wall)
				_deco(p + Vector3(0, 8.4, 0), Vector3(2.6, 0.35, 2.6), _m.lamp)
			else:
				_block(p + Vector3(0, 1.0, 0), Vector3(2.2, 2.0, 2.2), _m.crate)
				if iz % 2 == 0:
					_block(p + Vector3(0.3, 3.0, 0.2), Vector3(1.8, 2.0, 1.8), _m.crate)
	# cuves de coulée (couvert haut)
	_block(Vector3(x0 + 10.5 * s, 2.5, 0), Vector3(3, 5, 8), _m.rust)
	_deco(Vector3(x0 + 10.5 * s, 5.05, 0), Vector3(2.4, 0.06, 7.0), _m.molten)


## Le Canal : allée longue et dégagée, murets à trous, passerelle haute.
func _canal(s: int) -> void:
	var x0 := 30.0 * s
	# murets bas de chaque côté de l'allée, avec ouvertures
	for side in [-1, 1]:
		for z in [-28, -14, 0, 14, 28]:
			_block(Vector3(x0 + side * 6.5, 0.8, z), Vector3(1.0, 1.6, 8), _m.rust)
	# passerelle haute le long de l'allée
	var cx := x0 + 12.0 * s
	_block(Vector3(cx, 6.0, 0), Vector3(5, 1, 44), _m.metal)
	_deco(Vector3(cx - 2.6 * s, 6.6, 0), Vector3(0.2, 0.4, 44), _m.hazard)
	for z in [-18, 0, 18]:
		_block(Vector3(cx, 2.75, z), Vector3(1.2, 5.5, 1.2), _m.rust)
	_ramp(Vector3(cx, 2.85, 27.5), Vector3(5, 0.6, 13), 25.0, 0.0, _m.rust)
	_ramp(Vector3(cx, 2.85, -27.5), Vector3(5, 0.6, 13), -25.0, 0.0, _m.rust)
	# repères lumineux le long de l'allée (sensation de vitesse en dash)
	for z in range(-36, 37, 6):
		_deco(Vector3(x0, 0.03, z), Vector3(0.5, 0.05, 2.0), _m.lamp2)


## Tours hautes : plateformes de tir, atteintes par tremplin.
func _towers() -> void:
	for x in [-16, 16]:
		for z in [-24, 24]:
			var p := Vector3(x, 0, z)
			_block(p + Vector3(0, 6.5, 0), Vector3(3.5, 13, 3.5), _m.wall)
			_block(p + Vector3(0, 13.3, 0), Vector3(7, 0.6, 7), _m.metal)
			_deco(p + Vector3(0, 13.65, 0), Vector3(7.2, 0.15, 0.3), _m.hazard)
			_deco(p + Vector3(0, 12.6, 0), Vector3(3.7, 0.4, 3.7), _m.lamp)
			# tremplin au pied de la tour, côté centre de l'arène
			var side := Vector3(-signf(x) * 4.2, 0.05, 0)
			_pad(p + side, 1.5, Vector3(signf(x) * 2.6, 35.0, 0))


## Couverts bas devant les départs : abri contre les tirs tendus,
## mais les mortiers passent par-dessus.
func _spawn_covers() -> void:
	for s in [-1, 1]:
		_block(Vector3(-7, 0.8, s * 30), Vector3(6, 1.6, 1.2), _m.rust)
		_block(Vector3(7, 0.8, s * 30), Vector3(6, 1.6, 1.2), _m.rust)
		_block(Vector3(0, 0.8, s * 24), Vector3(4, 1.6, 1.2), _m.rust)
		_block(Vector3(-40 * s, 1, s * 40), Vector3(2, 2, 2), _m.crate)
		_block(Vector3(-40 * s, 3, s * 40), Vector3(2, 2, 2), _m.crate)


func _skyline() -> void:
	# Décor lointain dans le brouillard : tours de la fonderie
	var far := PS1.material(Color(0.3, 0.22, 0.28), "concrete", 0.0, 2.0)
	for i in 16:
		var a := i * TAU / 16.0
		var r := 74.0 + (i % 3) * 8.0
		var hh := 20.0 + (i * 7) % 15
		var mi := PS1.part(self, "box", Vector3(8, hh, 8), Vector3(cos(a) * r, hh / 2.0 - 2.0, sin(a) * r), far)
		mi.rotation.y = a
		PS1.part(self, "cyl", Vector3(1.2, 10, 1.5), Vector3(cos(a) * r, hh + 3.0, sin(a) * r), far)
		PS1.part(self, "box", Vector3(1.5, 0.6, 1.5), Vector3(cos(a) * r, hh + 8.2, sin(a) * r), _m.lamp)


func _pad(pos: Vector3, radius: float, launch: Vector3) -> void:
	pads.append([pos, radius, launch])
	PS1.part(self, "cyl", Vector3(radius, 0.12, 0), pos, _m.metal)
	PS1.part(self, "cyl", Vector3(radius * 0.75, 0.14, 0), pos + Vector3.UP * 0.02, _m.pad)
	for i in 3:
		PS1.part(self, "box", Vector3(0.25, 0.05, radius * 0.9), pos + Vector3(0, 0.1, 0), _m.metal, Vector3(0, i * 60.0, 0))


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
