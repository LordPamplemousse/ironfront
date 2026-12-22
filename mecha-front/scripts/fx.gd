class_name Fx
extends Node3D
## Particules low-poly (cubes qui volent et rétrécissent), explosions, ondes.

var parts := [] # [MeshInstance3D, vel, life, max_life, size, gravity]
var streaks := [] # [MeshInstance3D, life, max_life, épaisseur]
var smokes := [] # [MeshInstance3D, vel, life, max_life, taille début, taille fin]
var tethers := [] # [Callable a, Callable b, life, [maillons], couleur, sag]
var _box: BoxMesh
var _mats := {}


func _ready() -> void:
	_box = BoxMesh.new()
	_box.size = Vector3.ONE


func _mat(col: Color, glow: bool) -> Material:
	var key := "%s%s" % [col.to_html(), glow]
	if not _mats.has(key):
		_mats[key] = PS1.fx_material(col) if glow else PS1.material(col, "concrete")
	return _mats[key]


func burst(pos: Vector3, col: Color, count: int, speed: float, size: float, life: float, glow := true) -> void:
	for i in count:
		if parts.size() > 400:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = _box
		mi.material_override = _mat(col, glow)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = pos
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		var v := Vector3(randf_range(-1, 1), randf_range(-0.3, 1.2), randf_range(-1, 1)).normalized() * speed * randf_range(0.4, 1.0)
		var l := life * randf_range(0.6, 1.2)
		mi.scale = Vector3.ONE * size
		parts.append([mi, v, l, l, size, 12.0 if not glow else 4.0])


## Fumée épaisse : gros blocs gris qui gonflent, montent et traînent.
func smoke(pos: Vector3, vel: Vector3, col: Color, s0: float, s1: float, life: float) -> void:
	if smokes.size() > 160:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(col, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	mi.scale = Vector3.ONE * s0
	var l := life * randf_range(0.8, 1.2)
	smokes.append([mi, vel, l, l, s0, s1])


## Tir d'arme lourde : boule de feu en cône devant le canon, éclats de flamme,
## fumée noire qui traîne, et poussière soulevée au sol sous le tireur.
func muzzle_blast(pos: Vector3, dir: Vector3, power: float, ground := Vector3.INF) -> void:
	var fw := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var side := fw.cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var up := side.cross(fw).normalized()
	var p := clampf(power / 6.0, 0.4, 2.0)
	# cœur blanc et halo
	_sphere(pos + fw * 0.4, 0.15 + 0.12 * p, Color(1, 0.95, 0.7), 0.05)
	# boule de feu : gros blocs de flamme posés le long de l'axe du tir
	for i in int(4 + 3 * p):
		var along := randf_range(0.4, 2.6) * p
		var off := (side * randf_range(-1, 1) + up * randf_range(-1, 1)) * 0.25 * along
		var big := (0.22 + 0.16 * sin(PI * clampf(along / (2.6 * p), 0.0, 1.0))) * p
		var cc := Color(1, 0.78, 0.3) if along < 0.8 * p else (Color(1, 0.5, 0.1) if randf() < 0.7 else Color(0.85, 0.22, 0.05))
		stream(pos + fw * along + off, fw * randf_range(3.0, 7.0), cc, big, randf_range(0.08, 0.14))
	# langue de feu en cône : jaune au centre, orange puis rouge sur les bords
	var n := int(10 + 10 * p)
	for i in n:
		var spread := randf_range(0.0, 0.35)
		var a := randf() * TAU
		var d := (fw + (side * cos(a) + up * sin(a)) * spread).normalized()
		var hot := spread < 0.15
		var col := Color(1, 0.85, 0.4) if hot else (Color(1, 0.55, 0.12) if randf() < 0.6 else Color(0.9, 0.28, 0.06))
		stream(pos + fw * randf_range(0.0, 0.5), d * randf_range(14.0, 26.0) * p, col, randf_range(0.12, 0.26) * p, randf_range(0.07, 0.14))
	# pétales de flamme sur les côtés (frein de bouche)
	for s in [-1.0, 1.0]:
		streak(pos + fw * 0.2, (side * s + fw * 0.3).normalized(), 1.2 * p, Color(1, 0.7, 0.2), 0.08, 0.16 * p)
	# fumée noire et grise qui reste devant le canon
	for i in int(3 + 3 * p):
		var c := Color(0.2, 0.19, 0.18) if randf() < 0.5 else Color(0.38, 0.36, 0.34)
		smoke(pos + fw * randf_range(0.6, 2.2) * p, fw * randf_range(2.0, 5.0) + Vector3.UP * randf_range(0.6, 1.6) + side * randf_range(-1.0, 1.0), c, 0.2 * p, randf_range(0.5, 0.9) * p, randf_range(1.2, 2.0))
	# poussière soulevée au sol par le souffle
	if ground != Vector3.INF and p > 0.6:
		for i in int(4 + 4 * p):
			var a := randf() * TAU
			var o := Vector3(cos(a), 0, sin(a))
			smoke(ground + o * randf_range(0.6, 1.6) + Vector3.UP * 0.2, o * randf_range(3.0, 6.0) * p + Vector3.UP * 0.6, Color(0.55, 0.5, 0.42), 0.3, randf_range(1.0, 1.8) * p, randf_range(0.9, 1.5))


## Douille éjectée : grosse, lourde, garde sa taille et rebondit au sol.
func shell(pos: Vector3, vel: Vector3, big := false) -> void:
	if parts.size() > 400:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(Color(0.85, 0.62, 0.22), false)
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.13, 0.13, 0.36) * (1.5 if big else 1.0)
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	parts.append([mi, vel, 1.4, 1.4, 0.0, 26.0])


## Grosse douille d'obus (laiton) ou chargeur vide (acier sombre) : lourde, tourne, rebondit.
func casing(pos: Vector3, vel: Vector3, size: Vector3, col := Color(0.85, 0.62, 0.22), life := 2.6) -> void:
	if parts.size() > 400:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(col, false)
	add_child(mi)
	mi.global_position = pos
	mi.scale = size
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	parts.append([mi, vel, life, life, 0.0, 26.0])


## Particule lancée dans une direction précise (flammes).
func stream(pos: Vector3, vel: Vector3, col: Color, size: float, life: float) -> void:
	if parts.size() > 400:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(col, true)
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size
	parts.append([mi, vel, life, life, -size * 2.2, -3.0])


func explosion(pos: Vector3, radius: float, col: Color) -> void:
	_sphere(pos, radius * 0.4, Color(1, 0.95, 0.7), 0.08)
	_sphere(pos, radius * 0.75, col, 0.2)
	# boule de feu : gros blocs de flamme qui gonflent et montent
	for i in int(8 + radius * 3.0):
		var d := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized()
		var cc := Color(1, 0.8, 0.3) if randf() < 0.25 else (Color(1, 0.45, 0.08) if randf() < 0.6 else Color(0.8, 0.18, 0.04))
		stream(pos + d * radius * 0.3, d * randf_range(2.0, 6.0) * radius + Vector3.UP * 2.0, cc, randf_range(0.08, 0.15) * radius, randf_range(0.2, 0.35))
	# colonne de fumée noire qui reste
	for i in int(5 + radius * 2.0):
		var o := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * radius * 0.5
		var c2 := Color(0.16, 0.15, 0.15) if randf() < 0.5 else Color(0.34, 0.32, 0.3)
		smoke(pos + o + Vector3.UP * randf_range(0.0, radius * 0.6), o * 0.8 + Vector3.UP * randf_range(2.0, 4.5), c2, radius * 0.15, radius * randf_range(0.35, 0.6), randf_range(1.8, 3.0))
	# éclats incandescents et débris de béton
	burst(pos, Color(1, 0.75, 0.3), 14, radius * 5.0, 0.16, 0.5)
	burst(pos, Color(0.3, 0.28, 0.26), 10, radius * 3.0, 0.35, 1.0, false)
	# poussière soulevée au sol
	if pos.y < radius + 1.0:
		for i in 8:
			var a2 := TAU * i / 8.0
			var o2 := Vector3(cos(a2), 0, sin(a2))
			smoke(Vector3(pos.x, 0.3, pos.z) + o2 * radius * 0.4, o2 * radius * 2.2 + Vector3.UP * 0.5, Color(0.55, 0.5, 0.42), 0.3, radius * 0.5, 1.2)


func flash(pos: Vector3, col: Color, radius: float) -> void:
	_sphere(pos, radius * 0.8, Color(1, 1, 0.9), 0.06)
	_sphere(pos, radius * 1.2, col, 0.09)
	burst(pos, col, 6, 10.0, 0.18, 0.15)


## Étoile d'impact : éclats blancs nets qui jaillissent du point touché,
## orientés selon le coup. Lisible même dans la mêlée, et très bref.
func impact(pos: Vector3, dir: Vector3, col: Color, big := false) -> void:
	var n := 9 if big else 6
	var fw := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var side := fw.cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var up := side.cross(fw).normalized()
	for i in n:
		var a := TAU * float(i) / n + randf_range(-0.2, 0.2)
		var d := (side * cos(a) + up * sin(a)) * 0.8 + fw * 0.6
		var ln := randf_range(1.4, 2.6) * (1.5 if big else 1.0)
		streak(pos, d.normalized(), ln, Color(1, 1, 0.92), 0.09 if not big else 0.13, 0.13 if big else 0.09)
	# deux longues traînées dans le sens du coup
	streak(pos, fw, 3.5 if big else 2.2, col, 0.12, 0.16)
	streak(pos, (fw + up * 0.3).normalized(), 2.6 if big else 1.6, col, 0.1, 0.1)
	_sphere(pos, 0.9 if big else 0.55, Color(1, 1, 1), 0.05)


func ring(pos: Vector3, radius: float, col: Color, t := 0.35) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 12
	tm.ring_segments = 4
	mi.mesh = tm
	var m := PS1.fx_material(col)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.2, 1.0, 0.2)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(a): m.set_shader_parameter("albedo", Color(col, a)), 1.0, 0.0, t)
	tw.chain().tween_callback(mi.queue_free)


func _sphere(pos: Vector3, radius: float, col: Color, t: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var m := PS1.fx_material(col)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_method(func(a): m.set_shader_parameter("albedo", Color(col, a)), 1.0, 0.0, t)
	tw.chain().tween_callback(mi.queue_free)


## Trait électrique en zigzag entre deux points.
func arc(a: Vector3, b: Vector3, col: Color) -> void:
	var prev := a
	var n := 6
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		var mi := MeshInstance3D.new()
		mi.mesh = _box
		mi.material_override = _mat(col, true)
		add_child(mi)
		var mid := (prev + p) * 0.5
		mi.global_position = mid
		var ln := prev.distance_to(p)
		if ln > 0.01:
			mi.look_at(p, Vector3.UP if absf((p - prev).normalized().y) < 0.98 else Vector3.RIGHT)
		mi.scale = Vector3(0.08, 0.08, ln)
		parts.append([mi, Vector3.ZERO, 0.12, 0.12, 0.0, 0.0])
		prev = p


## Traînée de vitesse : trait lumineux étiré dans le sens du mouvement.
func streak(pos: Vector3, dir: Vector3, length: float, col: Color, life := 0.18, thick := 0.09) -> void:
	if streaks.size() > 160 or dir.length() < 0.01:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(col, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var d := dir.normalized()
	mi.global_position = pos - d * length * 0.5
	mi.look_at(mi.global_position + d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)
	mi.scale = Vector3(thick, thick, length)
	streaks.append([mi, life, life, thick])


## Faisceau droit et épais (tir rail) qui s'amincit en disparaissant.
func beam(a: Vector3, b: Vector3, col: Color, thick := 0.5, life := 0.35) -> void:
	var ln := a.distance_to(b)
	if ln < 0.1:
		return
	var d := (b - a) / ln
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(col, true)
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)
	mi.scale = Vector3(thick, thick, ln)
	streaks.append([mi, life, life, thick])
	# cœur blanc
	var core := MeshInstance3D.new()
	core.mesh = _box
	core.material_override = _mat(Color(1, 1, 1), true)
	add_child(core)
	core.global_transform = mi.global_transform
	core.scale = Vector3(thick * 0.35, thick * 0.35, ln)
	streaks.append([core, life * 0.6, life * 0.6, thick * 0.35])


## Zone d'impact annoncée au sol : cercle d'alerte + disque qui se remplit
## jusqu'à l'impact (au bout de t secondes).
func marker(pos: Vector3, radius: float, col: Color, t: float) -> void:
	var p := Vector3(pos.x, maxf(pos.y, 0.0) + 0.08, pos.z)
	var edge := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 20
	tm.ring_segments = 3
	edge.mesh = tm
	var em := PS1.fx_material(col)
	edge.material_override = em
	add_child(edge)
	edge.global_position = p
	edge.scale = Vector3(radius, 0.3, radius)
	var fill := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.04
	cm.radial_segments = 20
	fill.mesh = cm
	var fm := PS1.fx_material(Color(col, 0.35))
	fill.material_override = fm
	add_child(fill)
	fill.global_position = p
	fill.scale = Vector3(0.05, 1.0, 0.05)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill, "scale", Vector3(radius, 1.0, radius), t)
	tw.tween_method(func(a): em.set_shader_parameter("albedo", Color(col, 0.5 + 0.5 * absf(sin(a * 18.0)))), 0.0, t, t)
	tw.chain().tween_callback(edge.queue_free)
	tw.tween_callback(fill.queue_free)


func clear() -> void:
	for p in parts:
		p[0].queue_free()
	parts.clear()
	for s in streaks:
		s[0].queue_free()
	streaks.clear()
	for s in smokes:
		s[0].queue_free()
	smokes.clear()


## Chaîne à maillons tendue entre deux points qui bougent (grappin, harpons).
## a et b renvoient un Vector3, ou Vector3.INF quand l'extrémité a disparu.
func tether(a: Callable, b: Callable, life: float, col := Color(0.88, 0.86, 0.8), sag := 0.0) -> void:
	tethers.append([a, b, life, [], col, sag])
	_update_tether(tethers[tethers.size() - 1])


func _update_tether(t: Array) -> bool:
	var pa: Vector3 = t[0].call()
	var pb: Vector3 = t[1].call()
	var links: Array = t[3]
	if pa == Vector3.INF or pb == Vector3.INF:
		return false
	var ln := pa.distance_to(pb)
	if ln < 0.1:
		return true
	var n := clampi(int(ln / 0.55), 1, 70)
	while links.size() < n:
		var mi := MeshInstance3D.new()
		mi.mesh = _box
		# maillons acier clair / jaune sécurité : la chaîne se lit sur tous les fonds
		mi.material_override = _mat(t[4] if links.size() % 2 == 0 else Color(0.95, 0.72, 0.12), links.size() % 2 == 1)
		add_child(mi)
		links.append(mi)
	while links.size() > n:
		links.pop_back().queue_free()
	var d := (pb - pa) / maxf(ln, 0.001)
	var up := Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT
	for i in n:
		var u: float = (i + 0.5) / n
		var p: Vector3 = pa.lerp(pb, u) + Vector3.DOWN * float(t[5]) * 4.0 * u * (1.0 - u)
		var mi: MeshInstance3D = links[i]
		mi.global_position = p
		mi.look_at(p + d, up)
		# maillons alternés à plat / debout : on lit une vraie chaîne
		if i % 2 == 1:
			mi.rotate_object_local(Vector3.FORWARD, PI * 0.5)
		mi.scale = Vector3(0.26, 0.12, 0.62)
	return true


func _process(delta: float) -> void:
	for i in range(tethers.size() - 1, -1, -1):
		var t = tethers[i]
		t[2] -= delta
		if t[2] <= 0.0 or not _update_tether(t):
			for mi in t[3]:
				mi.queue_free()
			tethers.remove_at(i)
	if get_parent().get_parent().has_method("frozen") and get_parent().get_parent().frozen():
		return
	for i in range(smokes.size() - 1, -1, -1):
		var sm = smokes[i]
		sm[2] -= delta
		if sm[2] <= 0.0:
			sm[0].queue_free()
			smokes.remove_at(i)
			continue
		var kk: float = 1.0 - sm[2] / sm[3]
		sm[1] *= 1.0 - 2.5 * delta
		sm[1].y += 0.8 * delta
		sm[0].global_position += sm[1] * delta
		sm[0].rotate_y(delta * 0.6)
		# gonfle vite, puis se dissout (rétrécit) à la fin
		var sz: float = lerpf(sm[4], sm[5], 1.0 - pow(1.0 - kk, 3.0))
		if kk > 0.75:
			sz *= (1.0 - kk) / 0.25
		sm[0].scale = Vector3.ONE * sz
	for i in range(streaks.size() - 1, -1, -1):
		var s = streaks[i]
		s[1] -= delta
		if s[1] <= 0.0:
			s[0].queue_free()
			streaks.remove_at(i)
			continue
		var k: float = s[1] / s[2]
		s[0].scale.x = s[3] * k
		s[0].scale.y = s[3] * k
	for i in range(parts.size() - 1, -1, -1):
		var p = parts[i]
		var mi: MeshInstance3D = p[0]
		p[2] -= delta
		if p[2] <= 0.0:
			mi.queue_free()
			parts.remove_at(i)
			continue
		p[1].y -= p[5] * delta
		p[1] *= 1.0 - 2.0 * delta
		mi.global_position += p[1] * delta
		if p[4] == 0.0:
			# douille : tourne en l'air, rebondit sur le sol
			mi.rotate_object_local(Vector3.RIGHT, delta * 14.0)
			if mi.global_position.y < 0.08 and p[1].y < 0.0:
				mi.global_position.y = 0.08
				p[1] = Vector3(p[1].x * 0.5, -p[1].y * 0.35, p[1].z * 0.5)
		if p[4] > 0.0:
			mi.scale = Vector3.ONE * p[4] * (p[2] / p[3])
			mi.rotate_x(delta * 8.0)
		elif p[4] < -0.01:
			# flamme : grossit puis s'éteint
			mi.scale = Vector3.ONE * -p[4] * sin(PI * (1.0 - p[2] / p[3]))


# ---------------------------------------------------------------------------
# Effets des capacités spéciales (purement visuels)

## Colonne de lumière verticale qui s'amincit en disparaissant.
func column(pos: Vector3, height: float, width: float, col: Color, t := 0.45) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	var m := PS1.fx_material(col)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos + Vector3.UP * height * 0.5
	mi.scale = Vector3(width, height, width)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(0.02, height * 1.15, 0.02), t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(a): m.set_shader_parameter("albedo", Color(col, a)), 1.0, 0.0, t)
	tw.chain().tween_callback(mi.queue_free)


## Disque plat qui balaie le sol.
func shockwave(pos: Vector3, radius: float, col: Color, t := 0.4) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.06
	cm.radial_segments = 14
	cm.rings = 1
	mi.mesh = cm
	var m := PS1.fx_material(col)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.3, 1.0, 0.3)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_method(func(a): m.set_shader_parameter("albedo", Color(col, a)), 0.55, 0.0, t)
	tw.chain().tween_callback(mi.queue_free)


## Particules qui montent en spirale autour d'un point.
func spiral(pos: Vector3, col: Color, n: int, radius: float, rise: float, life: float) -> void:
	for i in n:
		var a := TAU * float(i) / float(n)
		var off := Vector3(cos(a), 0.0, sin(a))
		var tang := Vector3(-off.z, 0.0, off.x)
		stream(pos + off * radius + Vector3.UP * (float(i % 4) * 0.4), tang * radius * 3.5 + off * 0.8 + Vector3.UP * rise, col, 0.18, life)


## Croissant de lame : éventail de traits devant le mecha.
func slash_arc(center: Vector3, fwd: Vector3, radius: float, col: Color) -> void:
	var f := Vector3(fwd.x, 0.0, fwd.z).normalized()
	for i in 11:
		var a := lerpf(-1.1, 1.1, float(i) / 10.0)
		var d := f.rotated(Vector3.UP, a)
		var tang := d.rotated(Vector3.UP, -PI * 0.5)
		var w := 1.0 - absf(a) / 1.3
		streak(center + d * radius * 0.75, tang, radius * 0.32, col, 0.28, 0.08 + 0.22 * w)
		streak(center + d * radius * 0.6, tang, radius * 0.25, Color(1, 1, 1), 0.18, 0.05 + 0.08 * w)


## Signature commune au déclenchement d'une capacité.
func cast(pos: Vector3, col: Color, power := 1.0) -> void:
	shockwave(pos + Vector3.UP * 0.1, 5.5 * power, col, 0.45)
	ring(pos + Vector3.UP * 0.25, 6.5 * power, Color(1, 1, 1), 0.3)
	ring(pos + Vector3.UP * 1.4, 4.0 * power, col, 0.4)
	spiral(pos + Vector3.UP * 0.4, col, 18, 1.8 * power, 7.0, 0.65)


## Dôme de rings empilés (bouclier, forteresse).
func dome(pos: Vector3, radius: float, col: Color, t := 0.5) -> void:
	for i in 4:
		var h := float(i) / 4.0
		ring(pos + Vector3.UP * (0.3 + h * radius * 0.85), radius * cos(h * PI * 0.45), col, t + i * 0.06)


## Petite aura au pied du mecha tant qu'une capacité est active.
func aura(pos: Vector3, col: Color) -> void:
	ring(pos + Vector3.UP * 0.15, 2.6, col, 0.35)
	for i in 2:
		var a := randf() * TAU
		stream(pos + Vector3(cos(a), 0.3 + randf() * 1.5, sin(a)) * 1.3, Vector3(0, 4.0 + randf() * 2.0, 0), col, 0.14, 0.5)


## Arcs électriques qui partent dans toutes les directions.
func arc_burst(c: Vector3, radius: float, col: Color, n := 6) -> void:
	for i in n:
		var a := TAU * float(i) / float(n) + randf() * 0.5
		var tip := c + Vector3(cos(a) * radius, randf_range(-0.8, 1.2), sin(a) * radius)
		arc(c, tip, col)


## Souffle qui sort du réacteur (dans le dos) : jets en éventail vers l'arrière,
## anneau vertical et flash, au lieu d'une colonne vers le ciel.
func reactor_blast(pos: Vector3, back: Vector3, col: Color, power := 1.0) -> void:
	var b := Vector3(back.x, 0.0, back.z).normalized()
	if b.length() < 0.1:
		b = Vector3.BACK
	var side := b.cross(Vector3.UP).normalized()
	flash(pos, col, 2.5 * power)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var d := (b * 1.4 + side * cos(a) * 0.8 + Vector3.UP * sin(a) * 0.8).normalized()
		streak(pos, d, (3.5 + randf() * 2.0) * power, col, 0.35, 0.16 * power)
		if i % 3 == 0:
			streak(pos, d, 2.5 * power, Color(1, 1, 0.95), 0.25, 0.07)
	# anneau vertical qui s'élargit derrière le mecha
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 12
	tm.ring_segments = 4
	mi.mesh = tm
	var m := PS1.fx_material(col)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos + b * 0.6
	mi.look_at(pos + b * 2.0, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(0.3, 1.0, 0.3)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(4.5 * power, 1.0, 4.5 * power), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mi, "global_position", pos + b * 3.5 * power, 0.4)
	tw.tween_method(func(al): m.set_shader_parameter("albedo", Color(col, al)), 1.0, 0.0, 0.4)
	tw.chain().tween_callback(mi.queue_free)
	for i in 10:
		stream(pos, (b * 7.0 + side * randf_range(-4, 4) + Vector3.UP * randf_range(-2, 3)) * power, col, 0.16, 0.5)
