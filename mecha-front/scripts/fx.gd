class_name Fx
extends Node3D
## Particules low-poly (cubes qui volent et rétrécissent), explosions, ondes.

var parts := [] # [MeshInstance3D, vel, life, max_life, size, gravity]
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
	_sphere(pos, radius, col, 0.35)
	_sphere(pos, radius * 0.6, Color(1, 0.95, 0.6), 0.2)
	burst(pos, col, 18, radius * 4.0, 0.4, 0.6)
	burst(pos, Color(0.25, 0.22, 0.22), 10, radius * 2.0, 0.6, 0.9, false)


func flash(pos: Vector3, col: Color, radius: float) -> void:
	_sphere(pos, radius, Color(1, 1, 0.9), 0.07)
	_sphere(pos, radius * 1.6, col, 0.12)
	burst(pos, col, 6, 10.0, 0.18, 0.15)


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


func clear() -> void:
	for p in parts:
		p[0].queue_free()
	parts.clear()


func _process(delta: float) -> void:
	if get_parent().get_parent().has_method("frozen") and get_parent().get_parent().frozen():
		return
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
