class_name MechModel
## Modèles low-poly des trois mechas, faits de primitives.


static func _mat(m: Mech, col: Color, tex: String, em: float) -> ShaderMaterial:
	var x := PS1.material(col, tex, em)
	m.mats.append(x)
	return x


static func build(m: Mech) -> void:
	var d := m.data
	var c1 := _mat(m, d.color, "panel" if m.id != "bio" else "flesh", 0.0)
	var c2 := _mat(m, d.color2, "metal" if m.id != "bio" else "flesh", 0.0)
	var dark := _mat(m, Color(0.2, 0.19, 0.22), "metal", 0.0)
	var glow := _mat(m, d.glow, "metal", 1.4)
	var root := m.model

	m.hips = PS1.pivot(root, Vector3(0, 1.5, 0))
	m.torso = PS1.pivot(m.hips, Vector3.ZERO)
	var leg_w := 0.36
	var leg_x := 0.45
	match m.id:
		"therm":
			leg_w = 0.5
			leg_x = 0.6
		"elec":
			leg_w = 0.28
			leg_x = 0.38
	m.leg_l = PS1.pivot(root, Vector3(-leg_x, 1.5, 0))
	m.leg_r = PS1.pivot(root, Vector3(leg_x, 1.5, 0))
	for side in [m.leg_l, m.leg_r]:
		PS1.part(side, "box", Vector3(leg_w, 0.8, leg_w * 1.15), Vector3(0, -0.38, 0), c2)
		var knee := PS1.pivot(side, Vector3(0, -0.78, 0))
		PS1.part(knee, "box", Vector3(leg_w * 1.2, 0.25, leg_w * 1.3), Vector3(0, 0, 0.05), dark)
		PS1.part(knee, "box", Vector3(leg_w * 0.9, 0.62, leg_w), Vector3(0, -0.35, 0), c1)
		PS1.part(knee, "box", Vector3(leg_w * 1.3, 0.14, leg_w * 2.2), Vector3(0, -0.66, 0.12), dark)
		if side == m.leg_l:
			m.knee_l = knee
		else:
			m.knee_r = knee
	PS1.part(m.hips, "box", Vector3(leg_x * 2.0 + 0.2, 0.3, 0.6), Vector3(0, 0, 0), dark)

	var t := m.torso
	match m.id:
		"bio":
			PS1.part(t, "sphere", Vector3(0.78, 1.35, 0), Vector3(0, 0.62, 0), c1)
			PS1.part(t, "sphere", Vector3(0.55, 0.9, 0), Vector3(0, 0.55, 0.35), c2)
			for i in 4:
				PS1.part(t, "box", Vector3(1.35 - i * 0.12, 0.08, 0.08), Vector3(0, 0.25 + i * 0.22, 0.62 - i * 0.04), dark, Vector3(0, 0, 0))
			for i in 4:
				PS1.part(t, "prism", Vector3(0.22, 0.6, 0.22), Vector3(0, 0.5 + i * 0.28, -0.62 + i * 0.05), c2, Vector3(-35, 0, 0))
			m.head = PS1.pivot(t, Vector3(0, 1.25, 0.35))
			var head := m.head
			PS1.part(head, "sphere", Vector3(0.36, 0.55, 0), Vector3.ZERO, c1)
			PS1.part(head, "prism", Vector3(0.45, 0.6, 0.35), Vector3(0, -0.05, 0.3), c2, Vector3(90, 0, 0))
			PS1.part(head, "box", Vector3(0.12, 0.08, 0.05), Vector3(-0.13, 0.08, 0.3), glow)
			PS1.part(head, "box", Vector3(0.12, 0.08, 0.05), Vector3(0.13, 0.08, 0.3), glow)
			# sacs d'acide dorsaux
			PS1.part(t, "sphere", Vector3(0.28, 0.5, 0), Vector3(-0.4, 1.05, -0.55), glow)
			PS1.part(t, "sphere", Vector3(0.22, 0.4, 0), Vector3(0.42, 0.9, -0.58), glow)
		"elec":
			PS1.part(t, "box", Vector3(1.05, 0.75, 0.6), Vector3(0, 0.55, 0), c1)
			PS1.part(t, "prism", Vector3(1.2, 0.5, 0.62), Vector3(0, 1.15, 0), c1)
			PS1.part(t, "box", Vector3(0.5, 0.4, 0.2), Vector3(0, 0.6, 0.32), glow)
			PS1.part(t, "box", Vector3(0.7, 0.5, 0.5), Vector3(0, 0.45, -0.5), c2)
			for x in [-0.25, 0.25]:
				PS1.part(t, "cyl", Vector3(0.12, 0.7, 0), Vector3(x, 0.85, -0.6), glow)
			m.head = PS1.pivot(t, Vector3(0, 1.35, 0.05))
			var head := m.head
			PS1.part(head, "box", Vector3(0.45, 0.3, 0.5), Vector3.ZERO, c2)
			PS1.part(head, "box", Vector3(0.4, 0.08, 0.05), Vector3(0, 0.02, 0.26), glow)
			PS1.part(head, "cyl", Vector3(0.025, 0.9, 0), Vector3(-0.18, 0.5, -0.1), dark, Vector3(-15, 0, 0))
			PS1.part(head, "cyl", Vector3(0.025, 0.6, 0), Vector3(0.18, 0.4, -0.1), dark, Vector3(-15, 0, 0))
		"therm":
			PS1.part(t, "box", Vector3(1.7, 1.15, 1.15), Vector3(0, 0.7, 0), c1)
			PS1.part(t, "box", Vector3(1.4, 0.3, 0.2), Vector3(0, 0.6, 0.6), dark)
			for i in 3:
				PS1.part(t, "box", Vector3(1.2, 0.06, 0.05), Vector3(0, 0.5 + i * 0.1, 0.71), glow)
			for x in [-0.45, 0.45]:
				PS1.part(t, "cyl", Vector3(0.2, 1.3, 0.24), Vector3(x, 1.4, -0.45), dark)
				PS1.part(t, "cyl", Vector3(0.14, 0.1, 0), Vector3(x, 2.06, -0.45), glow)
			m.head = PS1.pivot(t, Vector3(0, 1.35, 0.25))
			var head := m.head
			PS1.part(head, "box", Vector3(0.55, 0.3, 0.45), Vector3.ZERO, c2)
			PS1.part(head, "box", Vector3(0.38, 0.08, 0.05), Vector3(0, 0.0, 0.23), glow)

	# Bras : gauche = corps à corps, droit = tir
	var sh_x := 0.85 if m.id != "therm" else 1.1
	m.arm_l = PS1.pivot(t, Vector3(-sh_x, 0.95, 0))
	m.arm_r = PS1.pivot(t, Vector3(sh_x, 0.95, 0))
	var al := m.arm_l
	var ar := m.arm_r
	match m.id:
		"bio":
			PS1.part(al, "sphere", Vector3(0.3, 0.55, 0), Vector3.ZERO, c2)
			PS1.part(al, "box", Vector3(0.3, 1.0, 0.3), Vector3(0, -0.55, 0), c1)
			for i in 3:
				PS1.part(al, "prism", Vector3(0.12, 0.7, 0.12), Vector3(-0.12 + i * 0.12, -1.3, 0.05), dark, Vector3(180, 0, -10 + i * 10))
			PS1.part(ar, "sphere", Vector3(0.3, 0.55, 0), Vector3.ZERO, c2)
			PS1.part(ar, "box", Vector3(0.28, 0.8, 0.28), Vector3(0, -0.45, 0), c1)
			PS1.part(ar, "sphere", Vector3(0.3, 0.55, 0), Vector3(0, -0.95, 0), glow)
		"elec":
			PS1.part(al, "box", Vector3(0.3, 0.3, 0.3), Vector3.ZERO, c2)
			PS1.part(al, "box", Vector3(0.22, 0.9, 0.22), Vector3(0, -0.5, 0), c1)
			PS1.part(al, "box", Vector3(0.06, 1.6, 0.25), Vector3(0, -1.6, 0.0), glow)
			PS1.part(ar, "box", Vector3(0.3, 0.3, 0.3), Vector3.ZERO, c2)
			PS1.part(ar, "box", Vector3(0.22, 0.6, 0.22), Vector3(0, -0.35, 0), c1)
			PS1.part(ar, "cyl", Vector3(0.12, 1.2, 0), Vector3(0, -1.0, 0), dark)
			for i in 3:
				PS1.part(ar, "cyl", Vector3(0.17, 0.06, 0), Vector3(0, -0.7 - i * 0.25, 0), glow)
		"therm":
			PS1.part(al, "box", Vector3(0.55, 0.5, 0.55), Vector3.ZERO, c2)
			PS1.part(al, "box", Vector3(0.38, 0.9, 0.38), Vector3(0, -0.55, 0), c1)
			PS1.part(al, "cyl", Vector3(0.12, 0.6, 0), Vector3(0, -1.1, 0), dark)
			PS1.part(al, "cyl", Vector3(0.42, 0.7, 0), Vector3(0, -1.5, 0), c2, Vector3(0, 0, 90))
			PS1.part(al, "box", Vector3(0.75, 0.1, 0.1), Vector3(0, -1.5, 0.36), glow)
			PS1.part(ar, "box", Vector3(0.55, 0.5, 0.55), Vector3.ZERO, c2)
			PS1.part(ar, "box", Vector3(0.65, 1.2, 0.65), Vector3(0, -0.75, 0), c1)
			for x in [-0.15, 0.15]:
				for z in [-0.15, 0.15]:
					PS1.part(ar, "box", Vector3(0.14, 0.05, 0.14), Vector3(x, -1.36, z), glow)
