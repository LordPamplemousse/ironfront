class_name Arena
extends Node3D
## Arène « Fonderie 7 » : béton brut en ruine, au fond d'une méga-structure, pensée pour exploiter les capacités des mechas :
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

## Arènes : 0 Fonderie 7, 1 Pont suspendu, 2 Hangar 9, 3 Toit 404.
const NAMES := ["FONDERIE 7", "PONT SUSPENDU", "HANGAR 9", "TOIT 404", "LA FOSSE", "ECHANGEUR", "ILOTS", "CIRCUIT", "ANNEAU", "CASCADE"]
const DESCS := ["Ruines de beton, tours et murs de course", "Au-dessus du vide : une chute = detruit",
	"Allees etroites, passerelles : corps a corps", "Pluie, neons, bord du toit mortel",
	"Anneau autour d'un puits : murs de course et tremplins vers le centre",
	"Trois niveaux au-dessus du vide : tunnel, voies de tir, perchoirs",
	"Iles suspendues reliees par des poutres : une poussee = une chute",
	"Trois couloirs : murs de course en zigzag, place centrale, rampes de glisse",
	"Boucle de murs de course autour d'une tour, terrasses et pentes de glisse",
	"Deux plateaux, deux longues pentes de glisse, murs suspendus au-dessus de la fosse"]
var layout := 0
## Une chute dans le vide détruit le mecha (pont, toit).
var void_fall := false


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.03, 0.075)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.environment = e
	add_child(env)
	# Soleil : ne sert qu'aux ombres portées (l'éclairage PS1 est dans le shader)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -Vector3(0.45, 0.8, 0.35), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.2

	_m.floor = PS1.material(Color(0.48, 0.47, 0.46), "floor", 0.0, 24.0)
	_m.wall = PS1.material(Color(0.52, 0.51, 0.5), "concrete", 0.0, 3.0)
	_m.metal = PS1.material(Color(0.46, 0.45, 0.44), "concrete", 0.0, 2.5)
	_m.rust = PS1.material(Color(0.42, 0.41, 0.4), "concrete", 0.0, 2.0)
	_m.rebar = PS1.material(Color(0.35, 0.2, 0.12), "metal", 0.0, 1.0)
	_m.rubble = PS1.material(Color(0.38, 0.37, 0.36), "concrete", 0.0, 1.0)
	_m.hazard = PS1.material(Color(1.0, 0.75, 0.1), "hazard", 0.0, 4.0)
	_m.lamp = PS1.material(Color(1.0, 0.55, 0.25), "metal", 1.5)
	_m.lamp2 = PS1.material(Color(0.3, 0.8, 1.0), "metal", 1.5)
	_m.crate = PS1.material(Color(0.44, 0.43, 0.42), "concrete", 0.0, 1.5)
	_m.molten = PS1.material(Color(1.0, 0.45, 0.08), "metal", 2.2)
	_m.pad = PS1.material(Color(0.4, 1.0, 0.5), "metal", 1.8)
	_m.steel = PS1.material(Color(0.32, 0.33, 0.36), "metal", 0.0, 2.0)
	_m.neon_p = PS1.material(Color(1.0, 0.2, 0.7), "metal", 2.0)
	_m.neon_c = PS1.material(Color(0.2, 0.9, 1.0), "metal", 2.0)
	_m.window = PS1.material(Color(1.0, 0.8, 0.45), "metal", 1.2)
	_m.dark = PS1.material(Color(0.12, 0.12, 0.14), "concrete", 0.0, 2.0)
	# Décor : texture calée sur le monde (même densité sur tous les blocs) et
	# déformation affine réduite, pour garder le grain PS1 sans étirements.
	var dens := {"floor": 0.5, "wall": 0.22, "metal": 0.25, "rust": 0.25, "rebar": 0.5, "rubble": 0.3, "hazard": 0.5, "crate": 0.3, "steel": 0.3, "dark": 0.22}
	for k in dens:
		var mm: ShaderMaterial = _m[k]
		mm.set_shader_parameter("world_uv", dens[k])
		mm.set_shader_parameter("affine", 0.3)

	match layout:
		1:
			e.background_color = Color(0.015, 0.03, 0.075)
			_bridge()
		2:
			e.background_color = Color(0.015, 0.03, 0.075)
			_hangar()
		3:
			e.background_color = Color(0.015, 0.03, 0.075)
			_roof()
		4:
			e.background_color = Color(0.015, 0.03, 0.075)
			_pit()
		5:
			e.background_color = Color(0.015, 0.03, 0.075)
			_interchange()
		6:
			e.background_color = Color(0.015, 0.03, 0.075)
			_islands()
		7:
			e.background_color = Color(0.015, 0.03, 0.075)
			_circuit()
		8:
			e.background_color = Color(0.015, 0.03, 0.075)
			_ring()
		9:
			e.background_color = Color(0.015, 0.03, 0.075)
			_cascade()
		10:
			e.background_color = Color(0.01, 0.02, 0.05)
			_menu_stage()
		11:
			e.background_color = Color(0.01, 0.02, 0.05)
			_garage_stage()
		_:
			_floor()
			_walls()
			_crucible()
			_forge(-1)
			_canal(1)
			_towers()
			_spawn_covers()
			_run_walls()
			_skyline()
			_ruins()
			_dust()
	_neon_digital()


# ================================================================ carcasses

## Épaves des mechas détruits pendant la manche : couvert solide (tirs et mechas).
var wrecks := []


## Hauteur du sol sous un point (-INF : le vide).
func ground_y(p: Vector3) -> float:
	var best := -INF
	for b in boxes:
		var t: Transform3D = b[0]
		var h: Vector3 = b[1]
		var lp := t.affine_inverse() * p
		var top := t.origin.y + h.y
		if absf(lp.x) <= h.x and absf(lp.z) <= h.z and top < p.y + 1.0 and top > best:
			best = top
	return best


func add_wreck(p: Vector3, yaw: float, col: Color) -> void:
	var gy := ground_y(p + Vector3.UP * 0.5)
	if gy == -INF or p.y - gy > 6.0:
		return
	var base := Vector3(p.x, gy, p.z)
	var holder := Node3D.new()
	add_child(holder)
	holder.position = base
	holder.rotation.y = yaw
	var burnt := PS1.material(col.darkened(0.65), "metal", 0.0, 1.0)
	var black := PS1.material(Color(0.08, 0.07, 0.07), "metal")
	PS1.part(holder, "box", Vector3(3.0, 1.4, 2.4), Vector3(0, 0.7, 0), burnt, Vector3(0, 0, 8))
	PS1.part(holder, "box", Vector3(2.0, 0.9, 1.8), Vector3(0.3, 1.7, 0.1), black, Vector3(-12, 20, 0))
	PS1.part(holder, "box", Vector3(0.6, 1.6, 0.6), Vector3(-1.2, 0.9, 0.9), burnt, Vector3(30, 0, 50))
	PS1.part(holder, "box", Vector3(0.7, 0.5, 1.8), Vector3(1.3, 0.25, -0.9), black, Vector3(0, 35, 0))
	PS1.part(holder, "box", Vector3(1.1, 0.15, 1.1), Vector3(0, 2.2, 0.0), _m.molten)
	# fumée et braises pour toute la manche
	var cp := CPUParticles3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3.ONE * 0.5
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.12, 0.11, 0.1)
	qm.material = sm
	cp.mesh = qm
	cp.amount = 18
	cp.lifetime = 2.6
	cp.direction = Vector3.UP
	cp.spread = 15.0
	cp.gravity = Vector3(0, 1.5, 0)
	cp.initial_velocity_min = 1.0
	cp.initial_velocity_max = 2.5
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.8
	cp.position = Vector3(0, 2.2, 0)
	holder.add_child(cp)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 2.2, 2.6)
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)
	sb.position = base + Vector3(0, 1.1, 0)
	sb.rotation.y = yaw
	var entry := [sb.transform, bs.size * 0.5, (bs.size * 0.5).length()]
	boxes.append(entry)
	wrecks.append([holder, sb, entry])


func clear_wrecks() -> void:
	for w in wrecks:
		boxes.erase(w[2])
		w[0].queue_free()
		w[1].free()
	wrecks.clear()


## Y a-t-il un sol sous ce point (pour l'IA, au bord du vide) ?
func floor_at(p: Vector3) -> bool:
	for b in boxes:
		var t: Transform3D = b[0]
		var h: Vector3 = b[1]
		var lp := t.affine_inverse() * p
		if absf(lp.x) <= h.x and absf(lp.z) <= h.z and t.origin.y + h.y < p.y + 1.5 and t.origin.y + h.y > p.y - 6.0:
			return true
	return false


# ================================================================ PONT SUSPENDU

## Long tablier au-dessus d'un gouffre industriel, une traverse au centre,
## deux plateformes latérales. Garde-corps bas avec des trous : un gros coup
## peut envoyer l'adversaire dans le vide.
func _bridge() -> void:
	void_fall = true
	spawns = [Vector3(0, 1, 40), Vector3(0, 1, -40)]
	spawns4 = [Vector3(0, 1, 40), Vector3(0, 1, -40), Vector3(32, 1, 0), Vector3(-32, 1, 0)]
	# tablier principal (nord-sud) et traverse (est-ouest)
	_block(Vector3(0, -0.5, 0), Vector3(14, 1, 92), _m.floor)
	_block(Vector3(0, -0.5, 0), Vector3(74, 1, 10), _m.floor)
	for s in [-1, 1]:
		# plateformes latérales
		_block(Vector3(s * 32, -0.5, 0), Vector3(16, 1, 18), _m.metal)
		_deco(Vector3(s * 32, 0.02, 0), Vector3(16, 0.04, 0.4), _m.hazard)
		_pad(Vector3(s * 36, 0.05, 6), 1.4, Vector3(-s * 6.0, 32.0, 0))
		# garde-corps bas, avec des trous
		for z in range(-42, 43, 12):
			if absf(z) < 6:
				continue
			_block(Vector3(s * 6.6, 0.45, z), Vector3(0.6, 0.9, 7.0), _m.steel)
		for x in [14, 24]:
			_block(Vector3(s * x, 0.45, s * 4.6), Vector3(6.0, 0.9, 0.6), _m.steel)
		# pylônes et haubans
		for z in [-26, 26]:
			_block(Vector3(s * 8.5, 9.0, z), Vector3(2.0, 22.0, 2.0), _m.wall)
			_deco(Vector3(s * 8.5, -20.0, z), Vector3(2.4, 20.0, 2.4), _m.wall)
			_cap(Vector3(s * 8.5, 19.6, z), 2.6)
			for k in 4:
				var a := Vector3(s * 8.5, 19.0, z)
				var b := Vector3(s * 7.0, 0.5, z + (k - 1.5) * 7.0)
				_cable(a, b)
		# murs de course suspendus au-dessus du vide : raccourcis
		_run_wall(Vector3(s * 13.0, -1.0, s * 18.0), Vector3(1.0, 7.0, 16.0))
	# couverts sur le tablier
	for z in [-30, -14, 14, 30]:
		_block(Vector3(signf(z) * 2.5, 0.8, z), Vector3(4, 1.6, 1.2), _m.rust)
	_block(Vector3(0, 1.0, 0), Vector3(4, 2, 4), _m.crate)
	_deco(Vector3(0, 2.02, 0), Vector3(4.2, 0.05, 0.4), _m.hazard)
	for z in range(-40, 41, 8):
		_deco(Vector3(0, 0.02, z), Vector3(0.4, 0.04, 3.0), _m.hazard)
	# le gouffre : cheminées et lueurs loin en dessous
	for i in 14:
		var a := i * TAU / 14.0
		var r := 46.0 + (i % 3) * 14.0
		var h := 30.0 + (i % 4) * 12.0
		_deco(Vector3(cos(a) * r, -60.0 + h * 0.5, sin(a) * r), Vector3(7, h, 7), _m.wall)
		_cap(Vector3(cos(a) * r, -60.0 + h + 0.3, sin(a) * r), 7.4)
	_deco(Vector3(0, -70, 0), Vector3(220, 1, 220), _m.molten)
	_dust()


func _cable(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var mi := PS1.part(self, "box", Vector3(0.12, 0.12, a.distance_to(b)), mid, _m.rebar)
	mi.look_at_from_position(mid, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)


# ================================================================ CARTES DE GAMEPLAY
# Repères de taille : course ~16 m/s, saut ~2,5 m de haut, saut + dash ~14 m,
# course murale ~1,6 s. Les trous de plus de 14 m demandent un mur de course
# ou un tremplin ; une poussée (charge, coup lourd, explosion) envoie dans le vide.

## Plateforme posée sur le vide : bords en rayures de danger.
func _plat(pos: Vector3, size: Vector3, mat: Material) -> void:
	_block(pos, size, mat)
	var top := pos.y + size.y / 2.0 + 0.02
	for f in [-1, 1]:
		_deco(Vector3(pos.x, top, pos.z + f * (size.z / 2.0 - 0.25)), Vector3(size.x, 0.04, 0.5), _m.hazard)
		_deco(Vector3(pos.x + f * (size.x / 2.0 - 0.25), top, pos.z), Vector3(0.5, 0.04, size.z), _m.hazard)
	# Structure porteuse : longrines de rive, caissons, et un pilier effilé
	# qui plonge dans le vide (les plateformes ne flottent plus).
	var bot := pos.y - size.y / 2.0
	for f in [-1, 1]:
		_deco(Vector3(pos.x, bot - 0.45, pos.z + f * (size.z / 2.0 - 0.35)), Vector3(size.x, 0.9, 0.7), _m.steel)
		_deco(Vector3(pos.x + f * (size.x / 2.0 - 0.35), bot - 0.45, pos.z), Vector3(0.7, 0.9, size.z - 1.4), _m.steel)
		# feux de rive sous la dalle
		_deco(Vector3(pos.x, bot - 0.95, pos.z + f * (size.z / 2.0 - 0.35)), Vector3(size.x * 0.6, 0.12, 0.2), _m.lamp)
	_deco(Vector3(pos.x, bot - 0.45, pos.z), Vector3(size.x - 1.4, 0.7, 0.6), _m.steel)
	_deco(Vector3(pos.x, bot - 0.45, pos.z), Vector3(0.6, 0.7, size.z - 1.4), _m.steel)
	var cw := minf(size.x, size.z) * 0.45
	var y := bot - 1.0
	for k in 4:
		var hk := 7.0 + k * 3.0
		_deco(Vector3(pos.x, y - hk * 0.5, pos.z), Vector3(cw, hk, cw), _m.dark)
		y -= hk
		cw *= 0.72


## Bloc tourné autour de l'axe vertical (poutres en biais, murs de course).
func _rblock(pos: Vector3, size: Vector3, ry: float, mat: Material) -> void:
	PS1.part(self, "box", size, pos, mat, Vector3(0, ry, 0))
	_collider(pos, size, Vector3(0, ry, 0))


## Poutre étroite entre deux points (on peut y marcher, et en tomber).
func _beam(a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a
	var flat := Vector2(d.x, d.z).length()
	var mid := (a + b) * 0.5 - Vector3(0, 0.4, 0)
	var ry := rad_to_deg(atan2(d.x, d.z))
	var rx := -rad_to_deg(atan2(d.y, flat))
	PS1.part(self, "box", Vector3(w, 0.8, d.length()), mid, _m.steel, Vector3(rx, ry, 0))
	_collider(mid, Vector3(w, 0.8, d.length()), Vector3(rx, ry, 0))
	# liseré de danger au milieu
	PS1.part(self, "box", Vector3(0.3, 0.05, d.length()), mid + Vector3(0, 0.42, 0), _m.hazard, Vector3(rx, ry, 0))
	# poutre en caisson : semelle plus large dessous
	PS1.part(self, "box", Vector3(w + 0.5, 0.35, d.length() - 0.4), mid - Vector3(0, 0.6, 0), _m.dark, Vector3(rx, ry, 0))


## Mur de course tourné, suspendu au-dessus du vide.
func _run_panel(c: Vector3, length: float, h: float, ry: float) -> void:
	_rblock(c, Vector3(1.0, h, length), ry, _m.wall)
	var r := Basis.from_euler(Vector3(0, deg_to_rad(ry), 0))
	for f in [-1, 1]:
		var off: Vector3 = r * Vector3(f * 0.53, 0, 0)
		PS1.part(self, "box", Vector3(0.05, 0.18, length - 0.4), c + off + Vector3(0, h * 0.15, 0), _m.lamp2, Vector3(0, ry, 0))
		PS1.part(self, "box", Vector3(0.05, 0.4, length - 0.4), c + off - Vector3(0, h * 0.5 - 0.3, 0), _m.hazard, Vector3(0, ry, 0))


## Le vide : fond incandescent très bas et colonnes qui plongent.
func _abyss(n: int, r0: float) -> void:
	_deco(Vector3(0, -80, 0), Vector3(260, 1, 260), _m.molten)
	for i in n:
		var a := i * TAU / float(n) + 0.3
		var r := r0 + (i % 3) * 12.0
		var h := 70.0 + (i % 4) * 10.0
		_deco(Vector3(cos(a) * r, -h * 0.5 - 4.0, sin(a) * r), Vector3(6, h, 6), _m.wall)
		_cap(Vector3(cos(a) * r, -12.0 - (i % 5) * 9.0, sin(a) * r), 6.4)
	_skyline()
	_dust()


# ---------------------------------------------------------------- LA FOSSE
## Anneau de béton autour d'un puits sans fond. Le centre (plateforme du
## treuil) ne s'atteint que par les tremplins ou par les murs de course
## tendus au-dessus du vide. Le bord extérieur est ouvert par endroits :
## les charges et les coups lourds y envoient l'adversaire.
func _pit() -> void:
	void_fall = true
	spawns = [Vector3(0, 1, 26), Vector3(0, 1, -26)]
	spawns4 = [Vector3(0, 1, 26), Vector3(0, 1, -26), Vector3(26, 1, 0), Vector3(-26, 1, 0)]
	# l'anneau : 4 dalles (intérieur ±14, extérieur ±38)
	for s in [-1, 1]:
		_plat(Vector3(0, -0.5, s * 26.0), Vector3(76, 1, 24), _m.floor)
		_plat(Vector3(s * 26.0, -0.5, 0), Vector3(24, 1, 28), _m.floor)
	# centre : plateforme du treuil, plus haute, avec un couvert
	_plat(Vector3(0, 1.5, 0), Vector3(12, 1, 12), _m.metal)
	_block(Vector3(0, 3.0, 0), Vector3(2.5, 2.0, 2.5), _m.crate)
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		_cable(Vector3(cos(a) * 5.0, 2.0, sin(a) * 5.0), Vector3(0, 40, 0))
	_deco(Vector3(0, 40, 0), Vector3(3, 3, 3), _m.steel)
	for s in [-1, 1]:
		for q in [0, 1]:
			var dz := Vector3(0, 0, s) if q == 0 else Vector3(s, 0, 0)
			var side := Vector3(dz.z, 0, dz.x)
			# tremplin au bord intérieur : saut vers le centre
			_pad(dz * 16.5 + side * 7.0 + Vector3(0, 0.05, 0), 1.4, -dz * 9.0 + Vector3(0, 24.0, 0) - side * 3.0)
			# mur de course au-dessus du vide, du bord jusqu'au centre
			_run_panel(dz * 10.0 + side * 3.6 + Vector3(0, 0.5, 0), 9.0, 6.0, 0.0 if q == 0 else 90.0)
		# coins : tours basses avec rampe, perchoirs de tir
		for t in [-1, 1]:
			var c := Vector3(s * 30.0, 0, t * 30.0)
			_block(c + Vector3(0, 2.5, 0), Vector3(8, 5, 8), _m.wall)
			_deco(c + Vector3(0, 5.05, 0), Vector3(8.2, 0.1, 0.5), _m.hazard)
			# rampe de la tour vers l'intérieur de l'anneau (5 m sur 10 m)
			var ra := rad_to_deg(atan2(5.0, 10.0))
			var rc := c + Vector3(-s * 9.0, 2.4, 0)
			PS1.part(self, "box", Vector3(11.4, 0.6, 4.5), rc, _m.metal, Vector3(0, 0, s * ra))
			_collider(rc, Vector3(11.4, 0.6, 4.5), Vector3(0, 0, s * ra))
		# couverts bas sur l'anneau (les mortiers passent par-dessus)
		_block(Vector3(-9, 0.8, s * 22.0), Vector3(5, 1.6, 1.2), _m.rust)
		_block(Vector3(9, 0.8, s * 30.0), Vector3(5, 1.6, 1.2), _m.rust)
		_block(Vector3(s * 22.0, 0.8, 9), Vector3(1.2, 1.6, 5), _m.rust)
		_block(Vector3(s * 30.0, 0.8, -9), Vector3(1.2, 1.6, 5), _m.rust)
		# murets au bord extérieur, avec des trous
		for k in [-20, 0, 20]:
			_block(Vector3(k, 0.5, s * 37.6), Vector3(9, 1.0, 0.8), _m.steel)
			_block(Vector3(s * 37.6, 0.5, k), Vector3(0.8, 1.0, 9), _m.steel)
	# lueur au fond du puits
	_deco(Vector3(0, -30, 0), Vector3(20, 0.6, 20), _m.molten)
	_abyss(16, 56.0)


# ---------------------------------------------------------------- ECHANGEUR
## Trois niveaux d'autoroute éventrée au-dessus du vide :
## - en bas, le tunnel central (corps à corps, sous les perchoirs) ;
## - à 4 m, deux voies latérales longues et dégagées (lignes de tir) ;
## - à 10 m, deux perchoirs aux extrémités (artillerie, sniper).
## Les rampes et les tremplins relient les niveaux ; les trous entre les voies
## donnent sur le vide, longés par des murs de course.
func _interchange() -> void:
	void_fall = true
	spawns = [Vector3(0, 11, 38), Vector3(0, 11, -38)]
	spawns4 = [Vector3(0, 11, 38), Vector3(0, 11, -38), Vector3(20, 5, 0), Vector3(-20, 5, 0)]
	# niveau bas : le tunnel central
	_plat(Vector3(0, -0.5, 0), Vector3(12, 1, 92), _m.floor)
	for z in [-24, -8, 8, 24]:
		_block(Vector3(signf(z) * 2.0, 0.8, z), Vector3(3.5, 1.6, 1.2), _m.rust)
	for s in [-1, 1]:
		# voies latérales à 4 m
		_plat(Vector3(s * 20.0, 3.5, 0), Vector3(12, 1, 60), _m.floor)
		for z in range(-26, 27, 13):
			_deco(Vector3(s * 20.0, 4.03, z), Vector3(0.4, 0.04, 4.0), _m.hazard)
		_block(Vector3(s * 20.0, 4.9, -6), Vector3(4, 1.8, 1.2), _m.rust)
		_block(Vector3(s * 20.0, 4.9, 12), Vector3(4, 1.8, 1.2), _m.rust)
		# rampes bas -> voies (au milieu, 26°)
		var ra := rad_to_deg(atan2(4.0, 8.0))
		PS1.part(self, "box", Vector3(9.2, 0.6, 7.0), Vector3(s * 10.0, 1.7, 0), _m.metal, Vector3(0, 0, s * ra))
		_collider(Vector3(s * 10.0, 1.7, 0), Vector3(9.2, 0.6, 7.0), Vector3(0, 0, s * ra))
		# perchoirs à 10 m aux deux bouts, au-dessus du tunnel
		_plat(Vector3(0, 9.5, s * 38.0), Vector3(54, 1, 12), _m.metal)
		_block(Vector3(-8, 11.0, s * 34.5), Vector3(5, 2.0, 1.0), _m.steel)
		_block(Vector3(8, 11.0, s * 34.5), Vector3(5, 2.0, 1.0), _m.steel)
		# piliers du perchoir (couvert dans le tunnel)
		for x in [-4.5, 4.5]:
			_block(Vector3(x, 4.5, s * 38.0), Vector3(1.5, 9.0, 1.5), _m.wall)
		for t in [-1, 1]:
			# tremplins : voie -> perchoir, tunnel -> voie
			_pad(Vector3(t * 20.0, 4.05, s * 27.0), 1.4, Vector3(0, 26.0, s * 5.0))
			_pad(Vector3(t * 3.5, 0.05, s * 18.0), 1.2, Vector3(t * 9.0, 20.0, 0))
			# murs de course dans les trous, au-dessus du vide
			_run_panel(Vector3(t * 10.0, 2.0, s * 24.0), 14.0, 7.0, 0.0)
	_abyss(18, 60.0)


# ---------------------------------------------------------------- ILOTS
## Îles de béton suspendues à des hauteurs différentes, reliées par des
## poutres étroites. Le centre est large ; les îles est et ouest sont hautes
## (tir à distance) ; les petites îles des coins ont des tremplins.
## Murs de course en biais entre les îles de départ et les îles hautes.
func _islands() -> void:
	void_fall = true
	spawns = [Vector3(0, 3, 34), Vector3(0, 3, -34)]
	spawns4 = [Vector3(0, 3, 34), Vector3(0, 3, -34), Vector3(32, 5, 0), Vector3(-32, 5, 0)]
	# centre
	_plat(Vector3(0, -0.5, 0), Vector3(18, 1, 18), _m.floor)
	_block(Vector3(0, 2.0, 0), Vector3(3, 4, 3), _m.wall)
	_block(Vector3(-5, 0.8, 5), Vector3(3, 1.6, 1.2), _m.rust)
	_block(Vector3(5, 0.8, -5), Vector3(3, 1.6, 1.2), _m.rust)
	for s in [-1, 1]:
		# îles de départ nord / sud (2 m)
		_plat(Vector3(0, 1.5, s * 34.0), Vector3(16, 1, 12), _m.floor)
		_block(Vector3(-4, 2.8, s * 30.0), Vector3(4, 1.6, 1.2), _m.rust)
		_block(Vector3(4, 2.8, s * 30.0), Vector3(4, 1.6, 1.2), _m.rust)
		# îles hautes est / ouest (4 m)
		_plat(Vector3(s * 32.0, 3.5, 0), Vector3(12, 1, 14), _m.metal)
		_block(Vector3(s * 29.0, 4.8, 0), Vector3(1.2, 1.6, 5), _m.steel)
		# poutres : centre -> départs, centre -> îles hautes
		_beam(Vector3(0, 0.0, s * 9.0), Vector3(0, 2.0, s * 28.0), 2.6)
		_beam(Vector3(s * 9.0, 0.0, 0), Vector3(s * 26.0, 4.0, 0), 2.4)
		for t in [-1, 1]:
			# petites îles des coins, tremplin vers l'île haute
			var c := Vector3(s * 22.0, -0.5, t * 22.0)
			_plat(c, Vector3(8, 1, 8), _m.metal)
			_pad(c + Vector3(0, 0.55, 0), 1.4, Vector3(s * 5.0, 24.0, -t * 8.0))
			# poutre fine départ -> coin
			_beam(Vector3(t * 7.0, 2.0, s * 28.0), Vector3(t * 19.0, 0.0, s * 25.5), 1.8)
			# mur de course en biais : île de départ -> île haute
			var a := Vector3(t * 8.0, 2.0, s * 28.0)
			var b := Vector3(t * 26.0, 4.0, s * 7.0)
			var mid := (a + b) * 0.5 + Vector3(0, 2.5, 0)
			var dir := b - a
			_run_panel(mid + Vector3(dir.z, 0, -dir.x).normalized() * 2.5 * float(s * t), Vector2(dir.x, dir.z).length() * 0.8, 7.0, rad_to_deg(atan2(dir.x, dir.z)))
	_abyss(20, 58.0)


# ================================================================ HANGAR 9

## Hangar fermé et étroit : allées entre des portiques de maintenance,
## passerelles le long des murs, plafond bas. Corps à corps garanti.
func _hangar() -> void:
	spawns = [Vector3(0, 1, 18), Vector3(0, 1, -18)]
	spawns4 = [Vector3(-28, 1, 16), Vector3(28, 1, -16), Vector3(28, 1, 16), Vector3(-28, 1, -16)]
	var hx := 34.0
	var hz := 22.0
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(hx * 2, hz * 2)
	pm.subdivide_width = 12
	pm.subdivide_depth = 8
	pm.material = _m.floor
	fl.mesh = pm
	add_child(fl)
	_collider(Vector3(0, -0.5, 0), Vector3(hx * 2 + 4, 1, hz * 2 + 4))
	var h := 14.0
	for s in [-1, 1]:
		_block(Vector3(0, h / 2, s * (hz + 0.5)), Vector3(hx * 2 + 2, h, 1), _m.wall)
		_block(Vector3(s * (hx + 0.5), h / 2, 0), Vector3(1, h, hz * 2 + 2), _m.wall)
		_deco(Vector3(0, 0.4, s * (hz - 0.3)), Vector3(hx * 2, 0.8, 0.4), _m.hazard)
		# grande porte fermée au fond
		_deco(Vector3(s * (hx - 0.1), 5.0, 0), Vector3(0.3, 10.0, 16.0), _m.steel)
		for z in range(-6, 7, 3):
			_deco(Vector3(s * (hx - 0.3), 5.0, z), Vector3(0.2, 10.0, 0.3), _m.hazard)
		# passerelles le long des murs longs, avec rampes
		_block(Vector3(0, 5.0, s * (hz - 2.5)), Vector3(36, 0.6, 5), _m.steel)
		_deco(Vector3(0, 5.32, s * (hz - 5.0)), Vector3(36, 0.08, 0.3), _m.hazard)
		# rampes aux deux bouts de la passerelle
		for e in [-1, 1]:
			var rz: float = -e * 21.0
			var rp: Vector3 = Vector3(e * 24.5, 2.45, s * (hz - 2.5))
			PS1.part(self, "box", Vector3(14.2, 0.5, 5), rp, _m.rust, Vector3(0, 0, rz))
			_collider(rp, Vector3(14.2, 0.5, 5), Vector3(0, 0, rz))
	# plafond bas (collision : on ne sort pas par le haut)
	_collider(Vector3(0, h + 0.5, 0), Vector3(hx * 2 + 4, 1, hz * 2 + 4))
	_deco(Vector3(0, h, 0), Vector3(hx * 2, 0.4, hz * 2), _m.dark)
	for x in range(-28, 29, 8):
		_deco(Vector3(x, h - 0.6, 0), Vector3(0.6, 0.8, hz * 2), _m.steel)
		for z in [-12, 0, 12]:
			_deco(Vector3(x, h - 1.4, z), Vector3(1.6, 0.3, 0.8), _m.lamp)
	# portiques de maintenance : deux rangées, allées étroites entre elles
	for x in [-20, -8, 8, 20]:
		for s in [-1, 1]:
			var c := Vector3(x, 0, s * 8.0)
			_block(c + Vector3(-2.2, 4.0, 0), Vector3(0.8, 8.0, 0.8), _m.steel)
			_block(c + Vector3(2.2, 4.0, 0), Vector3(0.8, 8.0, 0.8), _m.steel)
			_block(c + Vector3(0, 8.2, 0), Vector3(5.2, 0.6, 1.6), _m.steel)
			_deco(c + Vector3(0, 7.8, 0), Vector3(5.0, 0.2, 0.3), _m.hazard)
			# carcasse de mecha en maintenance
			_deco(c + Vector3(0, 3.2, 0), Vector3(2.4, 2.4, 1.8), _m.rust)
			_deco(c + Vector3(0, 4.8, 0.1), Vector3(1.0, 0.9, 1.0), _m.metal)
			_deco(c + Vector3(-0.6, 1.0, 0), Vector3(0.6, 2.0, 0.7), _m.metal)
			_deco(c + Vector3(0.6, 1.0, 0), Vector3(0.6, 2.0, 0.7), _m.metal)
			_collider(c + Vector3(0, 2.4, 0), Vector3(2.6, 4.8, 2.0))
	# piles de caisses : couverts et murs de saut
	for p in [Vector3(-14, 0, 0), Vector3(14, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
		_block(p + Vector3(0, 1.0, 0), Vector3(2.5, 2.0, 2.5), _m.crate)
	_block(Vector3(-27, 1.5, 0), Vector3(3, 3, 6), _m.crate)
	_block(Vector3(27, 1.5, 0), Vector3(3, 3, 6), _m.crate)
	# mur de course central
	_run_wall(Vector3(0, 0, 0), Vector3(14.0, 6.0, 1.0))


# ================================================================ TOIT 404

## Toit d'une tour, la nuit, sous la pluie : néons, climatiseurs, château
## d'eau, héliport. Le bord du toit est mortel.
func _roof() -> void:
	void_fall = true
	spawns = [Vector3(0, 1, 30), Vector3(0, 1, -30)]
	spawns4 = [Vector3(-26, 1, 26), Vector3(26, 1, -26), Vector3(26, 1, 26), Vector3(-26, 1, -26)]
	var hs := 36.0
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(hs * 2, hs * 2)
	pm.subdivide_width = 12
	pm.subdivide_depth = 12
	pm.material = _m.dark
	fl.mesh = pm
	add_child(fl)
	_collider(Vector3(0, -0.5, 0), Vector3(hs * 2, 1, hs * 2))
	# façade de la tour sous le toit (on la voit en tombant)
	_deco(Vector3(0, -40.5, 0), Vector3(hs * 2 - 0.5, 80, hs * 2 - 0.5), _m.wall)
	for y in range(-6, -78, -6):
		for s in [-1, 1]:
			for k in range(-30, 31, 6):
				if (k + y) % 4 == 0:
					_deco(Vector3(k, y, s * (hs - 0.2)), Vector3(2.4, 1.6, 0.3), _m.window)
					_deco(Vector3(s * (hs - 0.2), y, k), Vector3(0.3, 1.6, 2.4), _m.window)
	# parapet bas avec des brèches
	for s in [-1, 1]:
		for k in range(-30, 31, 12):
			_block(Vector3(k, 0.6, s * (hs - 0.4)), Vector3(8.0, 1.2, 0.8), _m.wall)
			_block(Vector3(s * (hs - 0.4), 0.6, k), Vector3(0.8, 1.2, 8.0), _m.wall)
	# héliport central
	PS1.part(self, "cyl", Vector3(8.0, 0.2, 0), Vector3(0, 0.05, 0), _m.steel)
	_deco(Vector3(0, 0.16, 0), Vector3(0.8, 0.05, 6.0), _m.hazard)
	_deco(Vector3(-2.0, 0.16, 0), Vector3(0.8, 0.05, 6.0), _m.hazard)
	_deco(Vector3(2.0, 0.16, 0), Vector3(0.8, 0.05, 6.0), _m.hazard)
	_deco(Vector3(0, 0.16, 0), Vector3(4.0, 0.05, 0.8), _m.hazard)
	# climatiseurs : couverts
	for p in [Vector3(-16, 0, 10), Vector3(16, 0, -10), Vector3(-10, 0, -18), Vector3(10, 0, 18), Vector3(-22, 0, -4), Vector3(22, 0, 4)]:
		_block(p + Vector3(0, 1.1, 0), Vector3(4.5, 2.2, 3.0), _m.steel)
		PS1.part(self, "cyl", Vector3(1.0, 0.2, 0), p + Vector3(0, 2.3, 0), _m.dark)
	# château d'eau sur pieds : plateforme haute, tremplin dessous
	for p in [Vector3(-22, 0, 22), Vector3(22, 0, -22)]:
		for dx in [-2.5, 2.5]:
			for dz in [-2.5, 2.5]:
				_block(p + Vector3(dx, 4.5, dz), Vector3(0.6, 9.0, 0.6), _m.steel)
		_block(p + Vector3(0, 9.3, 0), Vector3(7, 0.6, 7), _m.steel)
		PS1.part(self, "cyl", Vector3(3.0, 5.0, 0), p + Vector3(0, 12.1, 0), _m.rust)
		_pad(p + Vector3(signf(-p.x) * 5.0, 0.05, 0), 1.4, Vector3(signf(p.x) * 2.0, 32.0, 0))
	# panneaux à néons : murs de course
	for d in [[Vector3(-12, 0, 0), Vector3(1, 7, 14), _m.neon_p], [Vector3(12, 0, 0), Vector3(1, 7, 14), _m.neon_c],
			[Vector3(0, 0, -14), Vector3(14, 6, 1), _m.neon_c], [Vector3(0, 0, 14), Vector3(14, 6, 1), _m.neon_p]]:
		var base: Vector3 = d[0]
		var sz: Vector3 = d[1]
		_block(base + Vector3(0, sz.y / 2.0 + 0.8, 0), sz, _m.dark)
		_collider(base + Vector3(0, 0.4, 0), Vector3(sz.x, 0.8, sz.z))
		var long_x := sz.x > sz.z
		for f in [-1, 1]:
			var off := Vector3(0, 0, f * (sz.z / 2.0 + 0.03)) if long_x else Vector3(f * (sz.x / 2.0 + 0.03), 0, 0)
			var strip := Vector3(sz.x - 0.6, 0.3, 0.05) if long_x else Vector3(0.05, 0.3, sz.z - 0.6)
			for k in 3:
				_deco(base + off + Vector3(0, 2.0 + k * 1.9, 0), strip, d[2])
	# antenne
	_block(Vector3(30, 9.0, 30), Vector3(1.0, 18.0, 1.0), _m.steel)
	_deco(Vector3(30, 18.3, 30), Vector3(0.6, 0.6, 0.6), _m.neon_p)
	# la ville en contrebas
	for i in 26:
		var a := i * TAU / 26.0 + 0.1
		var r := 70.0 + (i % 4) * 16.0
		var h := 40.0 + (i % 5) * 18.0
		var c := Vector3(cos(a) * r, -70.0 + h * 0.5, sin(a) * r)
		_deco(c, Vector3(12, h, 12), _m.dark)
		for y in range(0, int(h) - 4, 6):
			if (i + y) % 3 != 0:
				_deco(c + Vector3(0, -h * 0.5 + y + 3.0, 0) - Vector3(cos(a), 0, sin(a)) * 6.1, Vector3(8, 1.2, 0.3) if absf(sin(a)) > 0.7 else Vector3(0.3, 1.2, 8), _m.window)
		_deco(c + Vector3(0, h * 0.5 + 0.4, 0), Vector3(3, 0.8, 3), _m.neon_p if i % 2 == 0 else _m.neon_c)
	_rain()


func _rain() -> void:
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.6, 0.7, 0.9, 0.6)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cp := CPUParticles3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(0.03, 0.9, 0.03)
	qm.material = rmat
	cp.mesh = qm
	cp.amount = 900
	cp.lifetime = 1.2
	cp.preprocess = 2.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(45, 1, 45)
	cp.direction = Vector3(0.15, -1, 0)
	cp.spread = 2.0
	cp.gravity = Vector3.ZERO
	cp.initial_velocity_min = 32.0
	cp.initial_velocity_max = 38.0
	cp.position = Vector3(0, 30.0, 0)
	add_child(cp)
	# éclaboussures au sol
	var sp := CPUParticles3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.12, 0.04, 0.12)
	sm.material = rmat
	sp.mesh = sm
	sp.amount = 200
	sp.lifetime = 0.25
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(36, 0, 36)
	sp.direction = Vector3.UP
	sp.spread = 40.0
	sp.gravity = Vector3(0, -9.8, 0)
	sp.initial_velocity_min = 1.0
	sp.initial_velocity_max = 2.5
	sp.position = Vector3(0, 0.1, 0)
	add_child(sp)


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
		# pilastres de béton, corniche et lampes de chantier : un vrai mur porteur
		for i in range(-4, 5):
			_deco(Vector3(i * 10.0, h / 2.0 + 0.6, s * (half - 0.1)), Vector3(1.6, h + 1.2, 0.5), _m.wall)
			_deco(Vector3(s * (half - 0.1), h / 2.0 + 0.6, i * 10.0), Vector3(0.5, h + 1.2, 1.6), _m.wall)
			_deco(Vector3(i * 10.0, 7.0, s * (half - 0.4)), Vector3(0.9, 0.35, 0.25), _m.lamp)
			_deco(Vector3(s * (half - 0.4), 7.0, i * 10.0), Vector3(0.25, 0.35, 0.9), _m.lamp)
			if i < 4:
				# fente d'aération entre deux pilastres
				_deco(Vector3(i * 10.0 + 5.0, 4.6, s * (half - 0.02)), Vector3(5.0, 0.5, 0.12), _m.dark)
				_deco(Vector3(s * (half - 0.02), 4.6, i * 10.0 + 5.0), Vector3(0.12, 0.5, 5.0), _m.dark)
		_deco(Vector3(0, h + 0.6, s * (half + 0.1)), Vector3(SIZE + 3, 1.2, 2.2), _m.wall)
		_deco(Vector3(s * (half + 0.1), h + 0.6, 0), Vector3(2.2, 1.2, SIZE + 3), _m.wall)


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
				# sommet éclaté : morceaux de béton et ferraille qui dépassent
				_deco(p + Vector3(0.5, 9.25, 0.3), Vector3(1.4, 0.5, 1.2), _m.wall)
				for k in 3:
					PS1.part(self, "box", Vector3(0.08, 1.4, 0.08), p + Vector3(-0.8 + k * 0.7, 9.6, -0.8 + k * 0.5), _m.rebar, Vector3(k * 12.0 - 10.0, 0, 15.0 - k * 10.0))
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
			_cap(p + Vector3(0, 12.6, 0), 3.7)
			# tremplin au pied de la tour, côté centre de l'arène
			var side := Vector3(-signf(x) * 4.2, 0.05, 0)
			_pad(p + side, 1.5, Vector3(signf(x) * 2.6, 35.0, 0))


## Murs de course : grandes dalles de béton isolées, faites pour courir dessus
## (en l'air, collé au mur, en allant vite). Bande lumineuse = mur praticable.
func _run_walls() -> void:
	# couloirs autour du creuset central
	for s in [-1, 1]:
		_run_wall(Vector3(s * 11.5, 0, 0), Vector3(1.0, 7.0, 20.0))
	# grandes dalles entre le centre et les départs
	for s in [-1, 1]:
		_run_wall(Vector3(0, 0, s * 17.0), Vector3(16.0, 6.0, 1.0))
	# dalles en biais près des tours, pour enchaîner tour -> mur -> sol
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_run_wall(Vector3(sx * 22.0, 0, sz * 34.0), Vector3(1.0, 8.0, 14.0))


func _run_wall(base: Vector3, size: Vector3) -> void:
	_block(base + Vector3(0, size.y / 2.0, 0), size, _m.wall)
	var long_x := size.x > size.z
	# bandes lumineuses sur les deux faces : le mur est fait pour la course
	for f in [-1, 1]:
		var off := Vector3(0, 0, f * (size.z / 2.0 + 0.03)) if long_x else Vector3(f * (size.x / 2.0 + 0.03), 0, 0)
		var strip := Vector3(size.x - 0.4, 0.18, 0.05) if long_x else Vector3(0.05, 0.18, size.z - 0.4)
		_deco(base + off + Vector3(0, size.y * 0.55, 0), strip, _m.lamp2)
		_deco(base + off + Vector3(0, 0.35, 0), Vector3(strip.x, 0.5, strip.z), _m.hazard)
	# sommet cassé
	_deco(base + Vector3(0, size.y + 0.2, 0), Vector3(size.x * 0.6 if long_x else 0.8, 0.4, 0.8 if long_x else size.z * 0.6), _m.wall)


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
	# MÉGA-STRUCTURE : l'arène est une plateforme au fond d'une construction
	# colossale. Colonnes géantes qui montent dans le noir, poutrelles au plafond,
	# murs de panneaux répétés, bandes lumineuses et grue de service.
	var far := PS1.material(Color(0.5, 0.49, 0.48), "concrete", 0.0, 3.0)
	var steel := PS1.material(Color(0.4, 0.41, 0.45), "panel", 0.0, 4.0)
	var dark := PS1.material(Color(0.1, 0.1, 0.12), "metal", 0.0, 2.0)
	var strip := PS1.material(Color(1.0, 0.5, 0.15), "metal", 1.8)
	var cold := PS1.material(Color(0.45, 0.75, 1.0), "metal", 1.6)
	# colonnes colossales en anneau
	for i in 12:
		var a := i * TAU / 12.0 + 0.26
		var r := 70.0
		var c := Vector3(cos(a) * r, 0, sin(a) * r)
		var col := PS1.part(self, "box", Vector3(12, 160, 12), c + Vector3(0, 60, 0), far)
		col.rotation.y = a
		# nervures et bandes lumineuses tous les 18 m
		for k in 8:
			var y := 6.0 + k * 18.0
			var rb := PS1.part(self, "box", Vector3(13.2, 1.2, 13.2), c + Vector3(0, y, 0), dark)
			rb.rotation.y = a
			var ls := PS1.part(self, "box", Vector3(13.4, 0.5, 13.4), c + Vector3(0, y + 0.9, 0), strip if k % 2 == 0 else cold)
			ls.rotation.y = a
		# arêtes lumineuses verticales : la silhouette se lit dans le noir
		var inward := -c.normalized()
		var side := inward.cross(Vector3.UP)
		for e in [-1.0, 1.0]:
			PS1.part(self, "box", Vector3(0.4, 150, 0.4), c + inward * 6.1 + side * e * 5.0 + Vector3(0, 70, 0), cold)
	# mur de fond : panneaux répétés derrière les colonnes
	for i in 24:
		var a := i * TAU / 24.0
		var r := 92.0
		var wp := PS1.part(self, "box", Vector3(25, 140, 3), Vector3(cos(a) * r, 50, sin(a) * r), steel)
		wp.rotation.y = -a + PI / 2.0
		for k in 5:
			var sl := PS1.part(self, "box", Vector3(18, 0.5, 3.4), Vector3(cos(a) * (r - 0.3), 12.0 + k * 22.0, sin(a) * (r - 0.3)), cold if (i + k) % 3 == 0 else dark)
			sl.rotation.y = -a + PI / 2.0
	# poutrelles géantes du plafond, croisées au-dessus de l'arène
	for k in 5:
		var off := -40.0 + k * 20.0
		PS1.part(self, "box", Vector3(170, 4, 3), Vector3(0, 62, off), dark)
		PS1.part(self, "box", Vector3(3, 4, 170), Vector3(off, 66, 0), dark)
		PS1.part(self, "box", Vector3(170, 0.4, 0.6), Vector3(0, 59.8, off), strip)
	# projecteurs suspendus sous les poutrelles
	for x in [-30, 30]:
		for z in [-30, 30]:
			PS1.part(self, "cyl", Vector3(0.15, 20, 0), Vector3(x, 50, z), dark)
			PS1.part(self, "box", Vector3(3, 1.2, 3), Vector3(x, 40, z), dark)
			PS1.part(self, "box", Vector3(2.4, 0.2, 2.4), Vector3(x, 39.3, z), strip)
	# grue de service immobile au-dessus du Canal
	PS1.part(self, "box", Vector3(4, 3, 110), Vector3(30, 52, 0), steel)
	PS1.part(self, "box", Vector3(6, 4, 6), Vector3(30, 48.5, -12), dark)
	PS1.part(self, "cyl", Vector3(0.12, 28, 0), Vector3(30, 33, -12), dark)
	PS1.part(self, "box", Vector3(3, 2, 3), Vector3(30, 18.5, -12), PS1.material(Color(1.0, 0.75, 0.1), "hazard", 0.0, 2.0))


## Ruines : dalles effondrées, piliers couchés, gravats et ferraille.
## Uniquement du décor bas (sans collision) : la carte de jeu ne change pas.
func _ruins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 # décor identique pour tout le monde
	# gravats éparpillés
	for i in 90:
		var p := Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 45))
		if p.length() < 9.0:
			continue
		var sz := rng.randf_range(0.25, 0.8)
		PS1.part(self, "box", Vector3(sz, sz * 0.6, sz * 0.8), p + Vector3.UP * sz * 0.25, _m.rubble, Vector3(rng.randf_range(-25, 25), rng.randf_range(0, 180), rng.randf_range(-25, 25)))
	# fissures sombres au sol
	var crack := PS1.material(Color(0.12, 0.12, 0.12), "concrete", 0.0, 1.0)
	for i in 28:
		var p := Vector3(rng.randf_range(-44, 44), 0.025, rng.randf_range(-44, 44))
		PS1.part(self, "box", Vector3(0.18, 0.02, rng.randf_range(2.0, 6.0)), p, crack, Vector3(0, rng.randf_range(0, 180), 0))
	# dalles du plafond tombées en travers du haut des murs (hors zone de jeu)
	for i in 10:
		var a := i * TAU / 10.0 + 0.3
		var r := 49.5
		var slab := PS1.part(self, "box", Vector3(7, 0.6, 4), Vector3(cos(a) * r, 10.5, sin(a) * r), _m.wall, Vector3(0, 0, 0))
		slab.rotation = Vector3(rng.randf_range(0.5, 0.8), -a, rng.randf_range(-0.2, 0.2))
		for k in 4:
			PS1.part(self, "box", Vector3(0.07, 1.6, 0.07), slab.position + Vector3(rng.randf_range(-2, 2), 1.2, rng.randf_range(-1, 1)), _m.rebar, Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)))
	# poutres du plafond effondrées, posées en travers au-dessus des murs
	for z in [-20.0, 25.0]:
		var b := PS1.part(self, "box", Vector3(70, 3, 3), Vector3(-18, 20, z), _m.wall)
		b.rotation = Vector3(0, 0.3, 0.5)
	# trous au plafond : colonnes de lumière froide qui tombent sur l'arène
	var shaft := PS1.material(Color(0.6, 0.7, 0.8), "metal", 0.6)
	for p in [Vector3(-22, 0, 12), Vector3(18, 0, -30), Vector3(6, 0, 28)]:
		PS1.part(self, "cyl", Vector3(2.5, 0.03, 0), p + Vector3.UP * 0.04, shaft)


## Poussière et petits débris qui tombent en permanence du plafond (visuel).
func _dust() -> void:
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(0.7, 0.68, 0.64)
	for kind in 2:
		var cp := CPUParticles3D.new()
		var qm := BoxMesh.new()
		qm.size = Vector3.ONE * (0.06 if kind == 0 else 0.25)
		qm.material = dmat
		cp.mesh = qm
		cp.amount = 260 if kind == 0 else 24
		cp.lifetime = 9.0 if kind == 0 else 3.5
		cp.preprocess = 9.0
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(48, 1, 48)
		cp.direction = Vector3.DOWN
		cp.spread = 8.0
		cp.gravity = Vector3(0, -0.6 if kind == 0 else -9.8, 0)
		cp.initial_velocity_min = 0.5 if kind == 0 else 1.0
		cp.initial_velocity_max = 1.5 if kind == 0 else 3.0
		cp.angular_velocity_min = -90.0
		cp.angular_velocity_max = 90.0
		cp.position = Vector3(0, 28.0, 0)
		add_child(cp)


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



## Sommet de pilier : dalle de béton sombre, corniche et quatre feux de
## balisage aux coins (au lieu d'une dalle entièrement lumineuse).
func _cap(p: Vector3, w: float) -> void:
	_deco(p, Vector3(w, 0.5, w), _m.dark)
	_deco(p + Vector3(0, -0.4, 0), Vector3(w + 0.3, 0.3, w + 0.3), _m.wall)
	var o := w * 0.5 - 0.25
	for c in [Vector3(o, 0.4, o), Vector3(-o, 0.4, o), Vector3(o, 0.4, -o), Vector3(-o, 0.4, -o)]:
		_deco(p + c, Vector3(0.35, 0.3, 0.35), _m.lamp)



# ================================================================ néon numérique

## Fragments numériques qui flottent (animés dans _process : visuel seul,
## aucune collision, aucun effet sur le jeu).
var _frags := []
var _frag_t := 0.0


## Ambiance bleu néon : arêtes lumineuses sur les blocs, panneaux holographiques
## de glyphes autour de l'arène, éclats numériques en lévitation, pluie de données.
func _neon_digital() -> void:
	if boxes.is_empty():
		return
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for b in boxes:
		var o: Vector3 = (b[0] as Transform3D).origin
		lo = lo.min(o)
		hi = hi.max(o)
	var c := (lo + hi) * 0.5
	var rad := maxf(hi.x - lo.x, hi.z - lo.z) * 0.5 + 6.0
	var floor_y := lo.y
	var cyan := PS1.material(Color(0.15, 0.75, 1.0), "metal", 2.2)
	var blue := PS1.material(Color(0.2, 0.35, 1.0), "metal", 2.2)
	var pink := PS1.material(Color(0.95, 0.2, 0.85), "metal", 2.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331 + layout
	# 1) arêtes néon sur le haut des blocs (et au pied des grands murs)
	var n := 0
	for b in boxes:
		if n > 260:
			break
		var t: Transform3D = b[0]
		var h: Vector3 = b[1]
		if h.y < 0.6 or maxf(h.x, h.z) < 1.4 or maxf(h.x, h.z) > 70.0:
			continue
		var mat: Material = cyan if rng.randf() < 0.6 else (blue if rng.randf() < 0.6 else pink)
		var top := h.y - 0.04
		for sx in [-1.0, 1.0]:
			_strip(t, Vector3(sx * (h.x - 0.03), top, 0), Vector3(0.07, 0.07, h.z * 2.0), mat)
		for sz in [-1.0, 1.0]:
			_strip(t, Vector3(0, top, sz * (h.z - 0.03)), Vector3(h.x * 2.0, 0.07, 0.07), mat)
		n += 4
		if h.y > 2.5:
			for sz in [-1.0, 1.0]:
				_strip(t, Vector3(0, -h.y + 0.25, sz * (h.z + 0.01)), Vector3(h.x * 2.0, 0.05, 0.05), mat)
			n += 2
	# 2) panneaux holographiques de glyphes, tout autour, à différentes hauteurs
	var cols := [Color(0.2, 0.75, 1.0), Color(0.3, 0.45, 1.0), Color(0.9, 0.25, 0.85), Color(0.2, 1.0, 0.8)]
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r := rad + rng.randf_range(4.0, 22.0)
		var w := rng.randf_range(4.0, 10.0)
		var hh := rng.randf_range(6.0, 18.0)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = floor_y + rng.randf_range(4.0, 26.0)
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(w, hh)
		mi.mesh = q
		mi.material_override = PS1.holo_material(Color(cols[rng.randi() % cols.size()], 0.6), rng.randf() * 50.0, Vector2(roundf(w * 2.0), roundf(hh * 1.6)))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = p
		mi.look_at(Vector3(c.x, p.y, c.z), Vector3.UP)
		mi.rotate_object_local(Vector3.UP, PI)
	# 3) fret numérique : gros blocs de données en lévitation (conteneurs
	#    filaires, amas de voxels, piles de dalles), peu nombreux mais lisibles
	var wire := func(parent: Node3D, sz: Vector3, mat: Material) -> void:
		var e := 0.09
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				PS1.part(parent, "box", Vector3(sz.x, e, e), Vector3(0, sy * sz.y * 0.5, sx * sz.z * 0.5), mat)
				PS1.part(parent, "box", Vector3(e, sz.y, e), Vector3(sx * sz.x * 0.5, 0, sy * sz.z * 0.5), mat)
				PS1.part(parent, "box", Vector3(e, e, sz.z), Vector3(sx * sz.x * 0.5, sy * sz.y * 0.5, 0), mat)
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.12, 0.12)
		var r := rng.randf_range(rad * 0.75, rad + 20.0)
		var p := c + Vector3(cos(a) * r, floor_y + rng.randf_range(12.0, 34.0), sin(a) * r)
		var col: Color = cols[rng.randi() % cols.size()]
		var root := Node3D.new()
		add_child(root)
		root.position = p
		var glow := PS1.fx_material(Color(col, 0.85))
		var face := PS1.fx_material(Color(col, 0.16))
		var kind := rng.randi() % 3
		if kind == 0:
			# conteneur de données : arêtes lumineuses, faces translucides, glyphes
			var sz := Vector3(rng.randf_range(3.0, 6.0), rng.randf_range(2.0, 3.5), rng.randf_range(2.0, 3.0))
			wire.call(root, sz, glow)
			PS1.part(root, "box", sz * 0.98, Vector3.ZERO, face)
			var g := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(sz.x * 0.8, sz.y * 0.6)
			g.mesh = q
			g.material_override = PS1.holo_material(Color(col, 0.7), rng.randf() * 40.0, Vector2(roundf(sz.x * 3.0), roundf(sz.y * 2.0)))
			root.add_child(g)
			g.position = Vector3(0, 0, sz.z * 0.5 + 0.02)
		elif kind == 1:
			# amas de voxels : cube qui se désagrège en petits cubes
			var n3 := 3
			var cs := rng.randf_range(0.7, 1.1)
			for x in n3:
				for y in n3:
					for z in n3:
						if rng.randf() < 0.45:
							continue
						var o := (Vector3(x, y, z) - Vector3.ONE) * cs * 1.15
						o += Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)) * cs
						PS1.part(root, "box", Vector3.ONE * cs * (0.8 if rng.randf() < 0.7 else 0.5), o, glow if rng.randf() < 0.3 else face)
			wire.call(root, Vector3.ONE * cs * 3.6, glow)
		else:
			# pile de dalles de données décalées
			var w := rng.randf_range(3.0, 5.0)
			for k in 4:
				var o := Vector3(rng.randf_range(-0.6, 0.6), k * 0.75, rng.randf_range(-0.6, 0.6))
				PS1.part(root, "box", Vector3(w, 0.18, w * 0.7), o, glow if k % 2 == 0 else face, Vector3(0, rng.randf_range(-20.0, 20.0), 0))
		for ch in root.get_children():
			if ch is GeometryInstance3D:
				(ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		_frags.append([root, p, Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.1, 0.1)), rng.randf() * TAU, rng.randf_range(0.6, 1.6)])
	# 4) pluie de données : traits lumineux qui tombent lentement au loin
	for k in 3:
		var cp := CPUParticles3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.06, 1.1)
		cp.mesh = qm
		cp.material_override = PS1.fx_material(Color([Color(0.2, 0.8, 1.0), Color(0.3, 0.45, 1.0), Color(0.9, 0.25, 0.85)][k], 0.55))
		cp.amount = 140
		cp.lifetime = 7.0
		cp.preprocess = 7.0
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(rad + 20.0, 2.0, rad + 20.0)
		cp.direction = Vector3.DOWN
		cp.spread = 0.0
		cp.gravity = Vector3.ZERO
		cp.initial_velocity_min = 4.0
		cp.initial_velocity_max = 9.0
		cp.particle_flag_align_y = true
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cp)
		cp.position = c + Vector3(0, floor_y + 40.0, 0)


func _strip(t: Transform3D, local: Vector3, size: Vector3, mat: Material) -> void:
	var mi := PS1.part(self, "box", size, Vector3.ZERO, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(t.basis, t * local)


func _process(delta: float) -> void:
	if _frags.is_empty():
		return
	_frag_t += delta
	for f in _frags:
		var mi: Node3D = f[0]
		var base: Vector3 = f[1]
		var spin: Vector3 = f[2]
		var ph: float = f[3]
		var bob: float = f[4]
		mi.rotation += spin * delta
		var p := base + Vector3(0, sin(_frag_t * 0.6 + ph) * bob, 0)
		# glitch : de temps en temps l'éclat saute d'un cran puis revient
		if randf() < 0.004:
			p += Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6))
		mi.position = p



# ================================================================ ARÈNES DE MOUVEMENT
# Pensées pour enchaîner sans s'arrêter : murs de course parallèles à 9 m
# (un saut mural traverse le couloir), pentes de glisse qui accélèrent,
# plusieurs étages reliés par des murs, des tremplins et des pentes.
# Repères : course ~24 m/s, course murale ~1,6 s (~35 m), saut mural ~9 m
# de côté, saut + double saut ~5 m de haut.

## Bord de l'arène : murs hauts (on peut y courir) + murs invisibles.
func _bounds(w: float, l: float, h: float) -> void:
	_block(Vector3(0, -0.5, 0), Vector3(w, 1, l), _m.floor)
	for s in [-1, 1]:
		_block(Vector3(0, h / 2.0, s * (l / 2.0 + 0.5)), Vector3(w + 2, h, 1), _m.wall)
		_block(Vector3(s * (w / 2.0 + 0.5), h / 2.0, 0), Vector3(1, h, l + 2), _m.wall)
		_collider(Vector3(0, 40, s * (l / 2.0 + 0.5)), Vector3(w + 2, 80, 1))
		_collider(Vector3(s * (w / 2.0 + 0.5), 40, 0), Vector3(1, 80, l + 2))
		_deco(Vector3(0, h + 0.4, s * (l / 2.0 + 0.5)), Vector3(w + 3, 0.8, 2.0), _m.dark)
		_deco(Vector3(s * (w / 2.0 + 0.5), h + 0.4, 0), Vector3(2.0, 0.8, l + 3), _m.dark)


## Mur de course posé au sol (axe X ou Z), avec ses bandes lumineuses.
func _flow_wall(c: Vector3, length: float, h: float, along_z: bool) -> void:
	var size := Vector3(1.0, h, length) if along_z else Vector3(length, h, 1.0)
	_run_wall(Vector3(c.x, c.y, c.z), size)


## Pente entre deux points (milieu du bord haut -> milieu du bord bas).
func _slope(top: Vector3, bottom: Vector3, width: float, mat: Material) -> void:
	var d := bottom - top
	var flat := Vector2(d.x, d.z).length()
	var ry := rad_to_deg(atan2(d.x, d.z))
	var rx := rad_to_deg(atan2(-d.y, flat))
	var mid := (top + bottom) * 0.5 - Vector3(0, 0.5, 0)
	_ramp(mid, Vector3(width, 1.0, d.length() + 0.6), rx, ry, mat)
	# flèches de glisse
	var dir := d.normalized()
	for k in 4:
		var p := top.lerp(bottom, 0.2 + k * 0.2) + Vector3(0, 0.06, 0)
		PS1.part(self, "box", Vector3(width * 0.35, 0.04, 0.5), p, _m.lamp2, Vector3(rx, ry, 0))
	# joues latérales (rien ne flotte)
	var side := dir.cross(Vector3.UP).normalized()
	for f in [-1, 1]:
		var hmax := absf(d.y)
		var wp: Vector3 = (top + bottom) * 0.5 + side * f * (width * 0.5 + 0.3)
		wp.y = minf(top.y, bottom.y) + hmax * 0.25
		PS1.part(self, "box", Vector3(0.6, hmax * 0.5, d.length() * 0.95), wp, _m.dark, Vector3(0, ry, 0))


## Bloc-immeuble avec toit praticable (couverts sur le toit).
func _tower_block(c: Vector3, size: Vector3) -> void:
	_block(c + Vector3(0, size.y / 2.0, 0), size, _m.wall)
	var top := c.y + size.y
	_deco(Vector3(c.x, top + 0.1, c.z), Vector3(size.x + 0.4, 0.2, size.z + 0.4), _m.dark)
	_block(Vector3(c.x, top + 0.75, c.z + size.z * 0.25), Vector3(size.x * 0.5, 1.5, 1.0), _m.steel)


## CIRCUIT : trois couloirs façon arène de vitesse.
## - centre : place surélevée de 5 m, deux grandes pentes de glisse vers les
##   départs, deux passerelles hautes qui la survolent ;
## - côtés : couloirs de murs de course en zigzag (murs à 9 m d'écart,
##   décalés) pour traverser toute l'arène sans toucher le sol ;
## - immeubles entre les couloirs, reliés par les passerelles ; tremplins.
func _circuit() -> void:
	_skyline()
	var W := 104.0
	var L := 170.0
	spawns = [Vector3(0, 1, 72), Vector3(0, 1, -72)]
	spawns4 = [Vector3(-40, 1, 72), Vector3(40, 1, -72), Vector3(40, 1, 72), Vector3(-40, 1, -72)]
	_bounds(W, L, 14.0)
	# place centrale + pentes de glisse
	_block(Vector3(0, 2.5, 0), Vector3(30, 5, 36), _m.metal)
	for s in [-1, 1]:
		_slope(Vector3(0, 5, s * 18), Vector3(0, 0, s * 44), 18.0, _m.floor)
		# accès latéraux (on y remonte en courant, on en redescend en glissant)
		for sz in [-1, 1]:
			_slope(Vector3(s * 15, 5, sz * 11), Vector3(s * 27, 0, sz * 11), 8.0, _m.floor)
	_block(Vector3(0, 8.0, 0), Vector3(3, 6, 3), _m.wall)
	for s in [-1, 1]:
		_block(Vector3(s * 8, 5.9, s * 8), Vector3(5, 1.8, 1.2), _m.rust)
	# couverts bas entre la place et les départs
	for s in [-1, 1]:
		for x in [-10.0, 10.0]:
			_block(Vector3(x, 0.9, s * 56.0), Vector3(5, 1.8, 1.2), _m.rust)
		_block(Vector3(0, 1.2, s * 62.0), Vector3(2.5, 2.4, 2.5), _m.crate)
	# immeubles et passerelles hautes
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_tower_block(Vector3(sx * 22, 0, sz * 48), Vector3(10, 8, 14))
		_tower_block(Vector3(sx * 22, 0, 0), Vector3(8, 12, 10))
		for sz in [-1, 1]:
			_pad(Vector3(sx * 13, 0.05, sz * 30), 1.5, Vector3(sx * 6.0, 30.0, sz * 14.0))
	for sz in [-1, 1]:
		_block(Vector3(0, 8.0, sz * 48), Vector3(34, 1, 6), _m.steel)
		_deco(Vector3(0, 8.55, sz * 48), Vector3(34, 0.05, 0.4), _m.hazard)
	# couloirs de murs de course en zigzag
	for sx in [-1, 1]:
		for z in [-62.0, -22.0, 18.0, 58.0]:
			_flow_wall(Vector3(sx * 32.0, 0, z), 26.0, 11.0, true)
		for z in [-42.0, -2.0, 38.0]:
			_flow_wall(Vector3(sx * 41.0, 0, z), 26.0, 11.0, true)
		# rebords en bout de couloir : on y prend son élan en glissant
		for sz in [-1, 1]:
			_block(Vector3(sx * 44, 2.0, sz * 78), Vector3(14, 4, 12), _m.metal)
			_slope(Vector3(sx * 44, 4, sz * 72), Vector3(sx * 44, 0, sz * 60), 12.0, _m.floor)
	_dust()


## ANNEAU : une piste circulaire autour d'une tour.
## - deux anneaux de murs de course décalés (rayons 22 et 31) : on fait le tour
##   en enchaînant les murs ;
## - quatre terrasses en périphérie, chacune avec une pente de glisse vers la piste ;
## - la tour centrale (14 m) se prend par les tremplins.
func _ring() -> void:
	_skyline()
	var R := 62.0
	spawns = [Vector3(0, 1, 46), Vector3(0, 1, -46)]
	spawns4 = [Vector3(0, 1, 46), Vector3(0, 1, -46), Vector3(46, 1, 0), Vector3(-46, 1, 0)]
	_block(Vector3(0, -0.5, 0), Vector3(R * 2 + 8, 1, R * 2 + 8), _m.floor)
	# enceinte à 16 pans (on peut y courir)
	for i in 16:
		var a := TAU * i / 16.0
		var c := Vector3(sin(a) * R, 7.0, cos(a) * R)
		_rblock(c, Vector3(1.2, 14.0, TAU * R / 16.0 + 1.0), rad_to_deg(a) + 90.0, _m.wall)
	for s in [-1, 1]:
		_collider(Vector3(0, 40, s * (R + 3)), Vector3(R * 2 + 10, 80, 1))
		_collider(Vector3(s * (R + 3), 40, 0), Vector3(1, 80, R * 2 + 10))
	# tour centrale
	_block(Vector3(0, 7, 0), Vector3(12, 14, 12), _m.wall)
	_deco(Vector3(0, 14.2, 0), Vector3(12.6, 0.4, 12.6), _m.dark)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		_pad(Vector3(sin(a) * 10.5, 0.05, cos(a) * 10.5), 1.4, Vector3(-sin(a) * 4.0, 38.0, -cos(a) * 4.0))
	# anneaux de murs de course
	for i in 8:
		var a := TAU * i / 8.0
		_run_panel(Vector3(sin(a) * 22.0, 5.0, cos(a) * 22.0), 15.0, 10.0, rad_to_deg(a) + 90.0)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		_run_panel(Vector3(sin(a) * 31.0, 5.0, cos(a) * 31.0), 15.0, 10.0, rad_to_deg(a) + 90.0)
	# terrasses et pentes de glisse vers la piste
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var d := Vector3(sin(a), 0, cos(a))
		var c := d * 50.0
		_rblock(c + Vector3(0, 2.5, 0), Vector3(16, 5, 14), rad_to_deg(a), _m.metal)
		_slope(d * 43.0 + Vector3(0, 5, 0), d * 30.0, 10.0, _m.floor)
		_block(c + Vector3(0, 6.0, 0) + d * 4.0, Vector3(4, 2, 4), _m.crate)
	# couverts bas sur la piste
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_rblock(Vector3(sin(a) * 26.5, 0.9, cos(a) * 26.5), Vector3(1.2, 1.8, 5.0), rad_to_deg(a), _m.rust)
	_dust()


## CASCADE : deux plateaux de 12 m face à face, reliés à la fosse centrale par
## deux grandes pentes de glisse ; des murs suspendus au-dessus de la fosse
## permettent de traverser en hauteur ; tremplins pour remonter.
func _cascade() -> void:
	_skyline()
	var W := 96.0
	var L := 180.0
	spawns = [Vector3(0, 13, 74), Vector3(0, 13, -74)]
	spawns4 = [Vector3(-26, 13, 74), Vector3(26, 13, -74), Vector3(26, 13, 74), Vector3(-26, 13, -74)]
	_bounds(W, L, 22.0)
	for s in [-1, 1]:
		# plateau
		_block(Vector3(0, 6, s * 72), Vector3(W, 12, 36), _m.metal)
		_deco(Vector3(0, 12.05, s * 54.3), Vector3(W, 0.05, 0.5), _m.hazard)
		# grande pente centrale + deux pentes étroites sur les côtés
		_slope(Vector3(0, 12, s * 54), Vector3(0, 0, s * 18), 24.0, _m.floor)
		for x in [-36.0, 36.0]:
			_slope(Vector3(x, 12, s * 54), Vector3(x, 0, s * 30), 8.0, _m.floor)
		# couverts sur le plateau
		for x in [-16.0, 16.0]:
			_block(Vector3(x, 13.0, s * 66), Vector3(6, 2, 1.2), _m.rust)
		_block(Vector3(0, 13.5, s * 80), Vector3(3, 3, 3), _m.crate)
		# tremplins pour remonter
		for x in [-22.0, 22.0]:
			_pad(Vector3(x, 0.05, s * 44.0), 1.5, Vector3(0, 36.0, s * 14.0))
	# fosse : piliers de couvert
	for p in [Vector3(-12, 0, -6), Vector3(12, 0, 6), Vector3(-26, 0, 8), Vector3(26, 0, -8)]:
		_block(p + Vector3(0, 3, 0), Vector3(3, 6, 3), _m.wall)
	# murs suspendus au-dessus de la fosse (on traverse en courant dessus)
	for sx in [-1, 1]:
		for z in [-36.0, 0.0, 36.0]:
			_run_panel(Vector3(sx * 28.0, 9.0, z), 22.0, 10.0, 0.0)
		for z in [-18.0, 18.0]:
			_run_panel(Vector3(sx * 37.0, 9.0, z), 22.0, 10.0, 0.0)
	_dust()



# ================================================================ décors des menus
# (hors de la liste des arènes jouables)

## Grand escalier numérique : marches sombres à arêtes néon, qui se
## détachent en haut et continuent en lévitation dans le vide.
func _digital_stairs(o: Vector3, steps: int, w: float, rise: float, run: float, dir: Vector3, floating: int) -> void:
	var side := dir.cross(Vector3.UP)
	var ry := rad_to_deg(atan2(dir.x, dir.z))
	var neon := PS1.material(Color(0.15, 0.75, 1.0), "metal", 2.2)
	var pink := PS1.material(Color(0.95, 0.2, 0.85), "metal", 2.2)
	for i in steps:
		var h := rise * (i + 1)
		var c := o + dir * (run * (i + 0.5)) + Vector3(0, h * 0.5, 0)
		_rblock(c, Vector3(w, h, run), ry, _m.dark)
		var top := o + dir * (run * i + 0.08) + Vector3(0, h + 0.03, 0)
		PS1.part(self, "box", Vector3(w, 0.06, 0.12), top, neon if i % 4 != 3 else pink, Vector3(0, ry, 0))
		for f in [-1.0, 1.0]:
			PS1.part(self, "box", Vector3(0.1, 0.06, run), o + dir * (run * (i + 0.5)) + side * f * w * 0.5 + Vector3(0, h + 0.03, 0), neon, Vector3(0, ry, 0))
	# marches qui se détachent et flottent, de plus en plus écartées
	var last := o + dir * (run * steps) + Vector3(0, rise * steps, 0)
	for k in floating:
		var t := float(k + 1)
		var c := last + dir * (run * t * 1.6) + Vector3(0, rise * t * 1.7, 0) + side * sin(t * 1.3) * 2.0
		var ww := w * (1.0 - t * 0.07)
		PS1.part(self, "box", Vector3(ww, rise, run * 0.9), c, _m.dark, Vector3(0, ry + sin(t) * 6.0, sin(t * 2.0) * 4.0))
		PS1.part(self, "box", Vector3(ww, 0.06, 0.12), c + Vector3(0, rise * 0.5 + 0.03, 0) - dir * run * 0.4, neon, Vector3(0, ry, 0))


## Sol numérique : dalle sombre quadrillée de lignes néon.
func _digital_floor(o: Vector3, w: float, l: float) -> void:
	_block(o + Vector3(0, -0.5, 0), Vector3(w, 1, l), _m.dark)
	var line := PS1.material(Color(0.12, 0.4, 0.9), "metal", 1.6)
	var x := -w * 0.5
	while x <= w * 0.5:
		PS1.part(self, "box", Vector3(0.06, 0.03, l), o + Vector3(x, 0.02, 0), line)
		x += 6.0
	var z := -l * 0.5
	while z <= l * 0.5:
		PS1.part(self, "box", Vector3(w, 0.03, 0.06), o + Vector3(0, 0.02, z), line)
		z += 6.0


## Fond de l'écran titre : esplanade numérique, grand escalier central et
## escaliers latéraux qui montent dans le vide.
func _menu_stage() -> void:
	spawns = [Vector3(-8, 1, 12), Vector3(8, 1, 12)]
	spawns4 = spawns + spawns
	_digital_floor(Vector3.ZERO, 120, 120)
	_digital_stairs(Vector3(0, 0, -12), 14, 26.0, 1.1, 2.6, Vector3(0, 0, -1), 9)
	_digital_stairs(Vector3(-30, 0, 6), 10, 10.0, 1.2, 2.4, Vector3(-0.7, 0, -0.7).normalized(), 7)
	_digital_stairs(Vector3(30, 0, 6), 10, 10.0, 1.2, 2.4, Vector3(0.7, 0, -0.7).normalized(), 7)
	_digital_stairs(Vector3(0, 0, 40), 8, 18.0, 1.0, 2.4, Vector3(0, 0, 1), 6)
	for s in [-1, 1]:
		_collider(Vector3(0, 20, s * 58.0), Vector3(120, 40, 1))
		_collider(Vector3(s * 58.0, 20, 0), Vector3(1, 40, 120))


## Hangar numérique : esplanade quadrillée, escalier monumental derrière les
## mechas suspendus, portique néon où s'accrochent les chaînes.
func _garage_stage() -> void:
	var o := Vector3(0, 160, 0)
	spawns = [o + Vector3(0, 2, 0), o + Vector3(6, 2, 0)]
	spawns4 = spawns + spawns
	_digital_floor(o + Vector3(0, 0, -4), 80, 60)
	_digital_stairs(o + Vector3(0, 0, -14), 12, 46.0, 1.3, 2.4, Vector3(0, 0, -1), 8)
	for s in [-1.0, 1.0]:
		_digital_stairs(o + Vector3(s * 30.0, 0, 4), 8, 8.0, 1.4, 2.2, Vector3(s, 0, 0), 5)
	# portique : deux poutres sombres à liserés néon, sur pylônes
	var neon := PS1.material(Color(0.15, 0.75, 1.0), "metal", 2.2)
	for z in [0.0, -8.5]:
		PS1.part(self, "box", Vector3(52, 0.9, 0.9), o + Vector3(0, 23.4, z), _m.dark)
		PS1.part(self, "box", Vector3(52, 0.08, 0.95), o + Vector3(0, 22.92, z), neon)
		for x in [-25.0, 25.0]:
			PS1.part(self, "box", Vector3(1.0, 23.4, 1.0), o + Vector3(x, 11.7, z), _m.dark)
			PS1.part(self, "box", Vector3(0.08, 23.0, 1.05), o + Vector3(x - 0.5, 11.7, z), neon)
