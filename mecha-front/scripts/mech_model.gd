class_name MechModel
## Modèles low-poly : le corps dépend de la famille, les bras de la classe.
## Pièces détachables : tête, bras, jambes, plastron (torse), réacteur.

const SERIALS := {"brawler": "07", "vanguard": "13", "heavy": "21", "striker": "34", "gunner": "42", "artillery": "56", "assault": "68"}


## Emblème peint sur le plastron (choisi au hangar).
const EMBLEMS := ["AUCUN", "ETOILE", "CRANE", "ECLAIR", "CIBLE", "CROCS",
	# stickers gagnés par les défis (6 à 17, dans l'ordre des défis)
	"GOUTTE", "CORNES", "CLE", "VISEUR", "VAGUE", "AILE", "FUSEE", "BOUCLIER", "HACHE", "DIAMANT", "COURONNE", "FLAMME"]
## Premiers stickers, disponibles d'emblée.
const FREE_STICKERS := 6


## Stickers : un sur le torse, un sur l'épaule gauche, un sur la jambe droite.
static func stickers(m: Mech, kinds: Array) -> void:
	var slots := [m.chest, m.arm_l, m.leg_r]
	for i in mini(kinds.size(), 3):
		if slots[i] != null:
			emblem(m, int(kinds[i]), slots[i], i)


static func emblem(m: Mech, kind: int, host: Node3D = null, slot := 0) -> void:
	if host == null:
		host = m.chest
	if kind <= 0 or host == null:
		return
	var box := Mech._local_aabb(host)
	var e := Node3D.new()
	e.name = "emblem"
	host.add_child(e)
	var s := clampf(minf(box.size.x, box.size.y) * 0.45, 0.32, 0.8)
	match slot:
		0: e.position = Vector3(box.get_center().x + box.size.x * 0.22, box.get_center().y + box.size.y * 0.12, box.end.z + 0.03)
		1:
			# épaule gauche : sur la face extérieure, en haut du bras
			e.position = Vector3(box.position.x - 0.03, box.end.y - minf(box.size.y * 0.18, 0.6), box.get_center().z)
			e.rotation_degrees = Vector3(0, -90, 0)
			s = clampf(minf(box.size.z, box.size.y) * 0.4, 0.28, 0.6)
		2:
			# jambe droite : face avant de la cuisse
			e.position = Vector3(box.get_center().x, box.end.y - minf(box.size.y * 0.25, 0.7), box.end.z + 0.03)
			s = clampf(minf(box.size.x, box.size.y) * 0.5, 0.26, 0.55)
	e.scale = Vector3.ONE * s
	var white := _mat(m, Color(0.92, 0.9, 0.82), "metal", 0.15)
	var red := _mat(m, Color(0.85, 0.12, 0.08), "metal", 0.3)
	var black := _mat(m, Color(0.05, 0.05, 0.05), "metal", 0.0)
	match kind:
		1: # étoile
			for a in [0, 60, 120]:
				PS1.part(e, "box", Vector3(1.0, 0.22, 0.04), Vector3.ZERO, white, Vector3(0, 0, a))
			PS1.part(e, "box", Vector3(0.35, 0.35, 0.05), Vector3.ZERO, red, Vector3(0, 0, 45))
		2: # crâne
			PS1.part(e, "box", Vector3(0.8, 0.7, 0.04), Vector3(0, 0.1, 0), white)
			PS1.part(e, "box", Vector3(0.5, 0.3, 0.04), Vector3(0, -0.35, 0), white)
			for x in [-0.18, 0.18]:
				PS1.part(e, "box", Vector3(0.2, 0.2, 0.05), Vector3(x, 0.12, 0.01), black)
			PS1.part(e, "box", Vector3(0.08, 0.12, 0.05), Vector3(0, -0.08, 0.01), black)
		3: # éclair
			PS1.part(e, "box", Vector3(0.2, 0.6, 0.04), Vector3(0.1, 0.28, 0), _mat(m, Color(1, 0.82, 0.1), "metal", 0.6), Vector3(0, 0, -25))
			PS1.part(e, "box", Vector3(0.45, 0.16, 0.04), Vector3(0, 0, 0), _mat(m, Color(1, 0.82, 0.1), "metal", 0.6))
			PS1.part(e, "box", Vector3(0.2, 0.6, 0.04), Vector3(-0.1, -0.28, 0), _mat(m, Color(1, 0.82, 0.1), "metal", 0.6), Vector3(0, 0, -25))
		4: # cible
			PS1.part(e, "cyl", Vector3(0.5, 0.04, 0), Vector3.ZERO, white, Vector3(90, 0, 0))
			PS1.part(e, "cyl", Vector3(0.36, 0.05, 0), Vector3(0, 0, 0.005), red, Vector3(90, 0, 0))
			PS1.part(e, "cyl", Vector3(0.2, 0.06, 0), Vector3(0, 0, 0.01), white, Vector3(90, 0, 0))
			PS1.part(e, "cyl", Vector3(0.08, 0.07, 0), Vector3(0, 0, 0.015), red, Vector3(90, 0, 0))
		5: # crocs
			PS1.part(e, "box", Vector3(0.9, 0.16, 0.04), Vector3(0, 0.3, 0), white)
			for x in [-0.3, 0.0, 0.3]:
				PS1.part(e, "box", Vector3(0.16, 0.42, 0.04), Vector3(x, 0.05, 0), white, Vector3(0, 0, 0))
				PS1.part(e, "box", Vector3(0.11, 0.11, 0.04), Vector3(x, -0.18, 0), white, Vector3(0, 0, 45))
			PS1.part(e, "box", Vector3(0.9, 0.06, 0.05), Vector3(0, 0.3, 0.01), red)
		6: # goutte de sang
			PS1.part(e, "box", Vector3(0.5, 0.5, 0.04), Vector3(0, -0.12, 0), red, Vector3(0, 0, 45))
			PS1.part(e, "box", Vector3(0.22, 0.4, 0.04), Vector3(0, 0.25, 0), red)
			PS1.part(e, "box", Vector3(0.1, 0.14, 0.05), Vector3(-0.1, -0.1, 0.01), white)
		7: # cornes
			for sx in [-1.0, 1.0]:
				PS1.part(e, "box", Vector3(0.16, 0.6, 0.04), Vector3(sx * 0.3, 0.15, 0), white, Vector3(0, 0, -sx * 30))
				PS1.part(e, "box", Vector3(0.12, 0.3, 0.04), Vector3(sx * 0.48, 0.5, 0), white, Vector3(0, 0, sx * 15))
			PS1.part(e, "box", Vector3(0.5, 0.35, 0.04), Vector3(0, -0.25, 0), red)
		8: # clé de mécanicien
			var y := _mat(m, Color(0.95, 0.7, 0.1), "metal", 0.3)
			PS1.part(e, "box", Vector3(0.16, 0.8, 0.04), Vector3.ZERO, y, Vector3(0, 0, 40))
			PS1.part(e, "box", Vector3(0.45, 0.2, 0.04), Vector3(0.28, 0.32, 0), y, Vector3(0, 0, 40))
			PS1.part(e, "box", Vector3(0.12, 0.14, 0.05), Vector3(0.3, 0.38, 0.01), black, Vector3(0, 0, 40))
		9: # viseur
			PS1.part(e, "cyl", Vector3(0.42, 0.04, 0), Vector3.ZERO, red, Vector3(90, 0, 0))
			PS1.part(e, "cyl", Vector3(0.32, 0.05, 0), Vector3(0, 0, 0.005), black, Vector3(90, 0, 0))
			PS1.part(e, "box", Vector3(1.0, 0.07, 0.06), Vector3(0, 0, 0.01), red)
			PS1.part(e, "box", Vector3(0.07, 1.0, 0.06), Vector3(0, 0, 0.01), red)
		10: # vague (glisse)
			var bl := _mat(m, Color(0.2, 0.6, 1.0), "metal", 0.6)
			for k in 3:
				PS1.part(e, "box", Vector3(0.9 - k * 0.15, 0.12, 0.04), Vector3(0.05 * k, 0.3 - k * 0.28, 0), bl, Vector3(0, 0, 12))
		11: # aile (course murale)
			for k in 4:
				PS1.part(e, "box", Vector3(0.9 - k * 0.18, 0.13, 0.04), Vector3(-k * 0.08, 0.3 - k * 0.18, 0), white, Vector3(0, 0, 18 - k * 6))
		12: # fusée (en l'air)
			PS1.part(e, "box", Vector3(0.24, 0.6, 0.04), Vector3(0, 0.05, 0), white, Vector3(0, 0, -35))
			PS1.part(e, "box", Vector3(0.16, 0.16, 0.04), Vector3(0.2, 0.32, 0), red, Vector3(0, 0, 10))
			PS1.part(e, "box", Vector3(0.18, 0.3, 0.05), Vector3(-0.22, -0.3, 0), _mat(m, Color(1, 0.55, 0.1), "metal", 1.0), Vector3(0, 0, -35))
		13: # bouclier (parade)
			PS1.part(e, "box", Vector3(0.7, 0.55, 0.04), Vector3(0, 0.12, 0), white)
			PS1.part(e, "box", Vector3(0.5, 0.5, 0.04), Vector3(0, -0.18, 0), white, Vector3(0, 0, 45))
			PS1.part(e, "box", Vector3(0.12, 0.7, 0.05), Vector3(0, 0, 0.01), red)
		14: # hache (exécution)
			PS1.part(e, "box", Vector3(0.12, 0.9, 0.04), Vector3(0, -0.05, 0), _mat(m, Color(0.45, 0.3, 0.15), "metal", 0.0), Vector3(0, 0, -20))
			PS1.part(e, "box", Vector3(0.45, 0.35, 0.05), Vector3(0.18, 0.3, 0.01), white, Vector3(0, 0, -20))
			PS1.part(e, "box", Vector3(0.08, 0.35, 0.06), Vector3(0.38, 0.23, 0.02), red, Vector3(0, 0, -20))
		15: # diamant (manche sans dommage)
			var cy := _mat(m, Color(0.4, 0.95, 1.0), "metal", 0.9)
			PS1.part(e, "box", Vector3(0.5, 0.5, 0.04), Vector3(0, -0.05, 0), cy, Vector3(0, 0, 45))
			PS1.part(e, "box", Vector3(0.7, 0.12, 0.05), Vector3(0, 0.18, 0.01), white)
		16: # couronne
			var gd := _mat(m, Color(1, 0.8, 0.15), "metal", 0.6)
			PS1.part(e, "box", Vector3(0.8, 0.26, 0.04), Vector3(0, -0.2, 0), gd)
			for x in [-0.32, 0.0, 0.32]:
				PS1.part(e, "box", Vector3(0.16, 0.32, 0.04), Vector3(x, 0.08, 0), gd)
				PS1.part(e, "box", Vector3(0.09, 0.09, 0.05), Vector3(x, 0.28, 0.01), red, Vector3(0, 0, 45))
		17: # flamme (dégâts)
			PS1.part(e, "box", Vector3(0.5, 0.5, 0.04), Vector3(0, -0.15, 0), _mat(m, Color(0.95, 0.3, 0.05), "metal", 1.0), Vector3(0, 0, 45))
			PS1.part(e, "box", Vector3(0.25, 0.55, 0.04), Vector3(0.05, 0.25, 0), _mat(m, Color(0.95, 0.3, 0.05), "metal", 1.0), Vector3(0, 0, -15))
			PS1.part(e, "box", Vector3(0.25, 0.3, 0.05), Vector3(0, -0.15, 0.01), _mat(m, Color(1, 0.85, 0.2), "metal", 1.2), Vector3(0, 0, 45))


static func _mat(m: Mech, col: Color, tex: String, em: float) -> ShaderMaterial:
	var x := PS1.material(col, tex, em)
	m.mats.append(x)
	return x


static func build(m: Mech) -> void:
	var d := m.data
	var fam: String = m.data.get("shape", m.id)
	# Blindage peint et usé, avec numéro de série au pochoir sur la plaque principale
	var serial: String = m.serial if m.serial != "" else SERIALS.get(m.cls, "00")
	var c1 := _mat(m, d.color, "plate:" + serial, 0.0)
	var c2 := _mat(m, d.color2, "plate", 0.0)
	var dark := _mat(m, Color(0.24, 0.23, 0.25), "joint", 0.0)
	var glow := _mat(m, d.glow, "metal", 1.4)
	var steel := _mat(m, Color(0.75, 0.75, 0.8), "metal", 0.2)
	var mats := {"c1": c1, "c2": c2, "dark": dark, "glow": glow, "steel": steel}
	var root := m.model

	m.hips = PS1.pivot(root, Vector3(0, 1.5, 0))
	m.torso = PS1.pivot(m.hips, Vector3.ZERO)
	var leg_w := 0.36
	var leg_x := 0.45
	match fam:
		"therm":
			leg_w = 0.5
			leg_x = 0.6
		"elec":
			leg_w = 0.28
			leg_x = 0.38
		"tank":
			leg_w = 0.6
			leg_x = 0.68
		"knight":
			leg_w = 0.34
			leg_x = 0.42
	if m.cls in ["heavy", "brawler"] and fam != "tank":
		leg_w *= 1.2
	elif m.cls == "striker":
		leg_w *= 0.85
	m.leg_l = PS1.pivot(root, Vector3(-leg_x, 1.5, 0))
	m.leg_r = PS1.pivot(root, Vector3(leg_x, 1.5, 0))
	for side in [m.leg_l, m.leg_r]:
		PS1.part(side, "box", Vector3(leg_w, 0.8, leg_w * 1.15), Vector3(0, -0.38, 0), c2)
		var knee := PS1.pivot(side, Vector3(0, -0.78, 0))
		PS1.part(knee, "box", Vector3(leg_w * 1.2, 0.25, leg_w * 1.3), Vector3(0, 0, 0.05), dark)
		var rev := m.cls == "striker"
		var shin := 0.84 if rev else 0.62
		PS1.part(knee, "box", Vector3(leg_w * 0.9, shin, leg_w), Vector3(0, -shin * 0.56, 0), c1)
		if rev:
			# jambe inversée : pied-griffe à trois orteils
			for zz in [-0.12, 0.12]:
				PS1.part(knee, "box", Vector3(0.1, 0.1, 0.55), Vector3(zz, -shin - 0.02, 0.2), dark, Vector3(0, zz * 120.0, 0))
			PS1.part(knee, "box", Vector3(0.1, 0.1, 0.4), Vector3(0, -shin - 0.02, -0.18), dark)
		else:
			PS1.part(knee, "box", Vector3(leg_w * 1.3, 0.14, leg_w * 2.2), Vector3(0, -0.66, 0.12), dark)
		if fam == "elec":
			PS1.part(knee, "box", Vector3(leg_w * 0.6, 0.2, 0.1), Vector3(0, -0.5, -leg_w * 0.6), glow)
		elif fam == "tank":
			# chenillettes / patins lourds
			PS1.part(knee, "box", Vector3(leg_w * 1.4, 0.3, leg_w * 2.4), Vector3(0, -0.58, 0.05), dark)
			for zz in [-0.3, 0.0, 0.3]:
				PS1.part(knee, "box", Vector3(leg_w * 1.45, 0.06, 0.08), Vector3(0, -0.42, zz), steel)
		elif fam == "siege":
			# vérins de stabilisation
			PS1.part(knee, "cyl", Vector3(0.08, 0.6, 0), Vector3(0, -0.3, -leg_w * 0.8), steel)
		elif fam == "knight":
			PS1.part(knee, "prism", Vector3(leg_w * 1.1, 0.35, 0.2), Vector3(0, 0.05, leg_w * 0.7), c2)
		if side == m.leg_l:
			m.knee_l = knee
		else:
			m.knee_r = knee
	PS1.part(m.hips, "box", Vector3(leg_x * 2.0 + 0.2, 0.3, 0.6), Vector3.ZERO, dark)

	var t := m.torso
	m.chest = PS1.pivot(t, Vector3(0, 0.6, 0.0))
	m.reactor = PS1.pivot(t, Vector3(0, 0.75, -0.55))
	var head_pos := Vector3(0, 1.3, 0.1)
	match fam:
		"bio":
			# duelliste léger : buste en V, plaques croisées, fente lumineuse
			PS1.part(t, "box", Vector3(0.85, 0.65, 0.55), Vector3(0, 0.5, 0), c1)
			PS1.part(t, "prism", Vector3(1.25, 0.55, 0.6), Vector3(0, 1.1, 0), c1)
			for x in [-1, 1]:
				PS1.part(m.chest, "box", Vector3(0.5, 0.5, 0.1), Vector3(x * 0.22, 0.05, 0.36), c2, Vector3(0, x * 12, x * -14))
			PS1.part(m.chest, "box", Vector3(0.08, 0.4, 0.05), Vector3(0, 0.05, 0.45), glow)
			PS1.part(m.reactor, "box", Vector3(0.7, 0.6, 0.4), Vector3.ZERO, c2)
			# fourreaux dorsaux croisés
			for x in [-1, 1]:
				PS1.part(m.reactor, "box", Vector3(0.1, 1.4, 0.16), Vector3(x * 0.22, 0.45, -0.25), dark, Vector3(0, 0, x * 22))
			head_pos = Vector3(0, 1.35, 0.08)
		"elec":
			PS1.part(t, "box", Vector3(0.95, 0.7, 0.5), Vector3(0, 0.55, 0), c1)
			PS1.part(t, "prism", Vector3(1.15, 0.5, 0.55), Vector3(0, 1.15, 0), c1)
			PS1.part(m.chest, "box", Vector3(1.0, 0.6, 0.15), Vector3(0, 0.0, 0.3), c2)
			PS1.part(m.chest, "box", Vector3(0.45, 0.35, 0.1), Vector3(0, 0.0, 0.4), glow)
			PS1.part(m.reactor, "box", Vector3(0.7, 0.55, 0.4), Vector3.ZERO, c2)
			for x in [-0.22, 0.22]:
				PS1.part(m.reactor, "cyl", Vector3(0.12, 0.75, 0), Vector3(x, 0.1, -0.2), glow)
				PS1.part(m.reactor, "cyl", Vector3(0.14, 0.2, 0.08), Vector3(x, -0.4, -0.2), dark)
			head_pos = Vector3(0, 1.35, 0.05)
		"therm":
			# cogneur « bulldozer » : buste en coin penché vers l'avant, pare-chocs
			# de démolition, grille de radiateur, cheminées couchées vers l'arrière
			PS1.part(t, "box", Vector3(1.5, 0.8, 1.0), Vector3(0, 0.45, -0.05), c1)
			PS1.part(t, "prism", Vector3(1.75, 0.7, 1.15), Vector3(0, 1.1, 0.05), c1, Vector3(-12, 0, 0))
			PS1.part(t, "box", Vector3(1.9, 0.18, 0.9), Vector3(0, 1.38, -0.1), dark)
			# pare-chocs : deux lames inclinées et des dents
			PS1.part(m.chest, "box", Vector3(1.7, 0.42, 0.18), Vector3(0, 0.3, 0.66), c2, Vector3(-20, 0, 0))
			PS1.part(m.chest, "box", Vector3(1.5, 0.28, 0.16), Vector3(0, -0.15, 0.7), dark, Vector3(15, 0, 0))
			for i in 5:
				PS1.part(m.chest, "prism", Vector3(0.14, 0.18, 0.14), Vector3(-0.56 + i * 0.28, 0.58, 0.72), dark)
			# grille de radiateur rougeoyante
			for i in 4:
				PS1.part(m.chest, "box", Vector3(0.8, 0.04, 0.05), Vector3(0, -0.02 + i * 0.07, 0.6), glow)
			PS1.part(m.reactor, "box", Vector3(1.2, 0.85, 0.55), Vector3(0, 0, -0.1), dark)
			for x in [-0.42, 0.42]:
				PS1.part(m.reactor, "cyl", Vector3(0.18, 1.2, 0), Vector3(x, 0.55, -0.45), dark, Vector3(-35, 0, 0))
				PS1.part(m.reactor, "cyl", Vector3(0.13, 0.08, 0), Vector3(x, 1.04, -0.8), glow, Vector3(-35, 0, 0))
			head_pos = Vector3(0, 1.3, 0.38)
		"mil":
			# châssis militaire : caisson trapu, plaques, réacteur en sac à dos
			PS1.part(t, "box", Vector3(1.2, 0.75, 0.75), Vector3(0, 0.5, 0), c1)
			PS1.part(t, "box", Vector3(1.4, 0.45, 0.85), Vector3(0, 1.05, 0), c1)
			PS1.part(m.chest, "box", Vector3(1.1, 0.5, 0.2), Vector3(0, 0.25, 0.45), c2)
			PS1.part(m.chest, "box", Vector3(0.5, 0.12, 0.06), Vector3(-0.25, 0.3, 0.56), glow)
			for i in 3:
				PS1.part(m.chest, "box", Vector3(1.0, 0.05, 0.05), Vector3(0, -0.1 - i * 0.1, 0.42), dark)
			PS1.part(m.reactor, "box", Vector3(0.9, 0.8, 0.45), Vector3(0, 0.05, -0.05), c2)
			PS1.part(m.reactor, "box", Vector3(0.7, 0.12, 0.08), Vector3(0, 0.3, -0.29), glow)
			PS1.part(m.reactor, "cyl", Vector3(0.12, 0.5, 0), Vector3(0.38, 0.55, -0.1), dark)
			head_pos = Vector3(0, 1.4, 0.15)
		"tank":
			# forteresse marchante : coque de char, glacis incliné, jupes latérales,
			# tourelle d'observation et lance-fumigènes
			PS1.part(t, "box", Vector3(2.0, 1.0, 1.4), Vector3(0, 0.6, -0.05), c1)
			PS1.part(t, "prism", Vector3(2.0, 0.55, 1.4), Vector3(0, 1.37, -0.05), c1)
			PS1.part(t, "box", Vector3(2.2, 0.1, 1.5), Vector3(0, 1.12, -0.05), dark)
			for x in [-1.08, 1.08]:
				PS1.part(t, "box", Vector3(0.12, 0.8, 1.35), Vector3(x, 0.45, 0.0), c2)
				for k in 3:
					PS1.part(t, "box", Vector3(0.14, 0.05, 1.3), Vector3(x, 0.2 + k * 0.25, 0.0), dark)
			# glacis avant incliné + rayures de danger
			PS1.part(m.chest, "box", Vector3(1.8, 0.9, 0.22), Vector3(0, 0.0, 0.72), c1, Vector3(-28, 0, 0))
			for i in 5:
				PS1.part(m.chest, "box", Vector3(0.16, 0.8, 0.05), Vector3(-0.64 + i * 0.32, 0.0, 0.85), dark, Vector3(-28, 0, 30))
			PS1.part(m.chest, "box", Vector3(0.5, 0.08, 0.06), Vector3(0, 0.4, 0.62), glow)
			# trappe et lance-fumigènes sur le dessus
			PS1.part(t, "cyl", Vector3(0.32, 0.12, 0), Vector3(0.45, 1.68, -0.25), dark)
			for x in [-0.75, -0.6]:
				for z in [0.25, 0.42]:
					PS1.part(t, "cyl", Vector3(0.06, 0.22, 0), Vector3(x, 1.68, z), dark, Vector3(35, 0, 0))
			PS1.part(m.reactor, "box", Vector3(1.4, 0.9, 0.6), Vector3(0, 0, -0.15), dark)
			for x in [-0.5, 0.5]:
				PS1.part(m.reactor, "box", Vector3(0.36, 0.6, 0.3), Vector3(x, -0.05, -0.55), c2)
				PS1.part(m.reactor, "cyl", Vector3(0.14, 0.06, 0), Vector3(x, -0.4, -0.55), glow)
			PS1.part(m.reactor, "cyl", Vector3(0.025, 1.6, 0), Vector3(0.6, 1.2, -0.2), steel, Vector3(-10, 0, 0))
			head_pos = Vector3(0, 1.62, 0.4)
		"siege":
			# châssis de batterie : buste incliné, caissons latéraux, antenne
			PS1.part(t, "box", Vector3(1.3, 0.8, 0.9), Vector3(0, 0.55, 0), c1)
			PS1.part(t, "prism", Vector3(1.4, 0.55, 0.9), Vector3(0, 1.15, 0), c2)
			for x in [-0.78, 0.78]:
				PS1.part(t, "box", Vector3(0.28, 0.6, 0.7), Vector3(x, 0.55, 0), c2)
			PS1.part(m.chest, "box", Vector3(1.1, 0.55, 0.2), Vector3(0, 0.0, 0.5), c1)
			PS1.part(m.chest, "box", Vector3(0.25, 0.25, 0.06), Vector3(0.3, 0.05, 0.61), glow)
			PS1.part(m.reactor, "box", Vector3(1.0, 0.7, 0.5), Vector3(0, 0, -0.05), dark)
			PS1.part(m.reactor, "cyl", Vector3(0.03, 1.4, 0), Vector3(-0.4, 0.9, -0.1), steel)
			head_pos = Vector3(0, 1.4, 0.2)
		"knight":
			# armure de chevalier : plastron bombé, jupe de plaques, croix lumineuse
			PS1.part(t, "box", Vector3(1.15, 0.8, 0.7), Vector3(0, 0.55, 0), c1)
			PS1.part(t, "prism", Vector3(1.35, 0.5, 0.75), Vector3(0, 1.15, 0), c1)
			for x in [-0.35, 0.35]:
				PS1.part(t, "box", Vector3(0.45, 0.4, 0.1), Vector3(x, 0.0, 0.35), c2, Vector3(15, 0, 0))
			PS1.part(m.chest, "sphere", Vector3(0.5, 0.7, 0), Vector3(0, 0.05, 0.3), c1)
			PS1.part(m.chest, "box", Vector3(0.1, 0.55, 0.05), Vector3(0, 0.05, 0.62), glow)
			PS1.part(m.chest, "box", Vector3(0.4, 0.1, 0.05), Vector3(0, 0.15, 0.62), glow)
			PS1.part(m.reactor, "box", Vector3(0.8, 0.7, 0.4), Vector3(0, 0, 0), c2)
			for x in [-0.3, 0.3]:
				PS1.part(m.reactor, "cyl", Vector3(0.12, 0.3, 0), Vector3(x, -0.4, -0.15), glow)
			head_pos = Vector3(0, 1.4, 0.1)
	m.head = PS1.pivot(t, head_pos)
	var h := m.head
	match fam:
		"bio":
			# casque anguleux à crête double et visière fendue
			PS1.part(h, "box", Vector3(0.4, 0.32, 0.45), Vector3.ZERO, c2)
			PS1.part(h, "prism", Vector3(0.42, 0.22, 0.2), Vector3(0, -0.12, 0.24), c1, Vector3(180, 0, 0))
			PS1.part(h, "box", Vector3(0.34, 0.05, 0.04), Vector3(0, 0.03, 0.24), glow)
			for x in [-1, 1]:
				PS1.part(h, "box", Vector3(0.05, 0.42, 0.08), Vector3(x * 0.14, 0.3, 0.05), c1, Vector3(-15, 0, -x * 28))
		"elec":
			PS1.part(h, "box", Vector3(0.45, 0.3, 0.5), Vector3.ZERO, c2)
			PS1.part(h, "box", Vector3(0.4, 0.08, 0.05), Vector3(0, 0.02, 0.26), glow)
			PS1.part(h, "cyl", Vector3(0.025, 0.9, 0), Vector3(-0.18, 0.5, -0.1), dark, Vector3(-15, 0, 0))
		"therm":
			# tête de bélier enfoncée entre les épaules
			PS1.part(h, "box", Vector3(0.6, 0.28, 0.5), Vector3.ZERO, c2)
			PS1.part(h, "prism", Vector3(0.62, 0.2, 0.25), Vector3(0, -0.06, 0.3), dark, Vector3(180, 0, 0))
			PS1.part(h, "box", Vector3(0.44, 0.06, 0.04), Vector3(0, 0.02, 0.26), glow)
		"mil":
			# casque à visière et antenne
			PS1.part(h, "box", Vector3(0.5, 0.35, 0.5), Vector3.ZERO, c1)
			PS1.part(h, "box", Vector3(0.56, 0.12, 0.2), Vector3(0, 0.02, 0.22), dark)
			PS1.part(h, "box", Vector3(0.42, 0.06, 0.04), Vector3(0, 0.02, 0.33), glow)
			PS1.part(h, "cyl", Vector3(0.02, 0.6, 0), Vector3(0.2, 0.4, -0.15), dark)
		"tank":
			# coupole d'observation : bloc bas, épiscopes, petite antenne
			PS1.part(h, "box", Vector3(0.8, 0.26, 0.6), Vector3.ZERO, dark)
			PS1.part(h, "box", Vector3(0.62, 0.14, 0.4), Vector3(0, 0.18, -0.03), c1)
			for x in [-0.22, 0.0, 0.22]:
				PS1.part(h, "box", Vector3(0.12, 0.06, 0.04), Vector3(x, 0.02, 0.31), glow)
		"siege":
			# tête-périscope : optique avancée
			PS1.part(h, "box", Vector3(0.4, 0.3, 0.4), Vector3.ZERO, c2)
			PS1.part(h, "cyl", Vector3(0.12, 0.35, 0), Vector3(0, 0.0, 0.3), dark, Vector3(90, 0, 0))
			PS1.part(h, "cyl", Vector3(0.09, 0.05, 0), Vector3(0, 0.0, 0.48), glow, Vector3(90, 0, 0))
		"knight":
			# heaume à crête
			PS1.part(h, "box", Vector3(0.42, 0.45, 0.45), Vector3.ZERO, c1)
			PS1.part(h, "box", Vector3(0.36, 0.05, 0.05), Vector3(0, 0.03, 0.23), glow)
			PS1.part(h, "box", Vector3(0.06, 0.25, 0.55), Vector3(0, 0.32, -0.02), c2)
	match m.cls:
		"sniper":
			PS1.part(h, "cyl", Vector3(0.07, 0.3, 0), Vector3(0.25, 0.05, 0.2), steel, Vector3(90, 0, 0))
		"recon":
			PS1.part(h, "cyl", Vector3(0.28, 0.05, 0), Vector3(0, 0.35, -0.1), steel, Vector3(25, 0, 0))
			PS1.part(h, "cyl", Vector3(0.02, 0.4, 0), Vector3(0, 0.2, -0.1), dark)

	# Bras : gauche = arme de mêlée, droit = arme de tir (ou bouclier)
	var sh_x := 0.85 if fam != "therm" else 1.05
	if fam == "tank":
		sh_x = 1.25
	elif m.cls == "brawler":
		sh_x += 0.1
	m.arm_l = PS1.pivot(t, Vector3(-sh_x, 0.95, 0))
	m.arm_r = PS1.pivot(t, Vector3(sh_x, 0.95, 0))
	_shoulder(m.arm_l, fam, mats)
	_shoulder(m.arm_r, fam, mats)
	_melee_arm(m, m.arm_l, mats)
	_gun_arm(m, m.arm_r, mats)
	# Equipement dorsal de classe (sur le réacteur : il part avec lui)
	match m.cls:
		"artillery":
			# silhouette asymétrique : gros caisson lance-roquettes à droite,
			# tube de mortier et antenne radar à gauche
			PS1.part(m.reactor, "box", Vector3(0.95, 0.8, 1.0), Vector3(0.6, 0.85, 0.1), c1, Vector3(-15, 0, 0))
			PS1.part(m.reactor, "box", Vector3(1.0, 0.1, 1.05), Vector3(0.6, 1.27, 0.0), dark, Vector3(-15, 0, 0))
			for ix in 3:
				for iz in 2:
					PS1.part(m.reactor, "cyl", Vector3(0.1, 0.06, 0), Vector3(0.32 + ix * 0.28, 1.3, 0.25 - iz * 0.3), glow, Vector3(-15, 0, 0))
			PS1.part(m.reactor, "box", Vector3(0.1, 0.9, 0.1), Vector3(0.12, 0.6, 0.0), steel)
			PS1.part(m.reactor, "cyl", Vector3(0.22, 1.5, 0), Vector3(-0.45, 1.0, -0.05), dark, Vector3(20, 0, 0))
			PS1.part(m.reactor, "cyl", Vector3(0.17, 0.06, 0), Vector3(-0.45, 1.72, 0.22), glow, Vector3(20, 0, 0))
			PS1.part(m.reactor, "cyl", Vector3(0.03, 1.1, 0), Vector3(-0.75, 1.0, -0.2), steel)
			PS1.part(m.reactor, "cyl", Vector3(0.3, 0.04, 0), Vector3(-0.75, 1.55, -0.2), steel, Vector3(60, 0, 0))
		"recon":
			for x in [-0.45, 0.45]:
				PS1.part(m.reactor, "box", Vector3(0.35, 0.18, 0.35), Vector3(x, 0.55, 0.0), steel)
				PS1.part(m.reactor, "box", Vector3(0.12, 0.06, 0.12), Vector3(x, 0.66, 0.0), glow)
		"heavy":
			PS1.part(m.reactor, "box", Vector3(0.9, 0.6, 0.5), Vector3(0.0, -0.1, -0.3), steel)
		"assault":
			# fourreau dorsal et propulseurs
			PS1.part(m.reactor, "box", Vector3(0.12, 1.3, 0.2), Vector3(0.35, 0.3, -0.25), dark, Vector3(0, 0, -25))
			for x in [-0.25, 0.25]:
				PS1.part(m.reactor, "cyl", Vector3(0.1, 0.3, 0), Vector3(x, -0.45, -0.25), mt_glow_hack(m))
		"brawler":
			# épaulières blindées et bloc d'enrouleur du grappin
			for x in [-1, 1]:
				PS1.part(m.torso, "box", Vector3(0.7, 0.25, 0.75), Vector3(x * (sh_x + 0.05), 1.3, 0.0), dark, Vector3(0, 0, -x * 15))
			PS1.part(m.reactor, "cyl", Vector3(0.3, 0.4, 0), Vector3(0.0, 0.0, -0.3), steel, Vector3(0, 0, 90))
		"gunner":
			# lance-grenades dorsal et radar d'épaule
			PS1.part(m.reactor, "box", Vector3(0.5, 0.4, 0.5), Vector3(-0.45, 0.6, 0.0), dark)
			for i in 3:
				PS1.part(m.reactor, "cyl", Vector3(0.09, 0.1, 0), Vector3(-0.6 + i * 0.15, 0.82, 0.1), glow)
			PS1.part(m.reactor, "box", Vector3(0.25, 0.25, 0.08), Vector3(0.45, 0.8, 0.0), steel, Vector3(-20, 0, 0))
		"striker":
			# ailerons de propulsion
			for x in [-1, 1]:
				PS1.part(m.reactor, "prism", Vector3(0.12, 1.1, 0.45), Vector3(x * 0.45, 0.5, -0.15), c1, Vector3(-40, 0, x * 25))
				PS1.part(m.reactor, "cyl", Vector3(0.1, 0.25, 0), Vector3(x * 0.3, -0.35, -0.2), glow)

	_mechanics(m, mats, leg_w, sh_x)
	_ac_kit(m, mats, leg_w, sh_x)


## Traits de machines de guerre façon AC première génération (design original) :
## épaulières anguleuses, sac de propulseurs dorsal, trappe de cockpit,
## prises d'air, plaques de cuisse, genouillères, pieds larges.
static func _ac_kit(m: Mech, mt: Dictionary, leg_w: float, sh_x: float) -> void:
	var fam: String = m.data.get("shape", m.id)
	var big := 1.25 if m.cls in ["brawler", "heavy"] else (0.8 if m.cls in ["striker", "vanguard"] else 1.0)
	# épaulières : plaque principale inclinée + arête, sur le pivot du bras (part avec lui)
	if fam != "tank":
		for arm in [m.arm_l, m.arm_r]:
			var sx := signf(arm.position.x)
			PS1.part(arm, "box", Vector3(0.55 * big, 0.14, 0.7 * big), Vector3(sx * 0.12, 0.32, 0.0), mt.c1, Vector3(0, 0, -sx * 18))
			PS1.part(arm, "box", Vector3(0.12, 0.42 * big, 0.66 * big), Vector3(sx * 0.36 * big, 0.12, 0.0), mt.c2)
			PS1.part(arm, "box", Vector3(0.5 * big, 0.05, 0.08), Vector3(sx * 0.12, 0.38, 0.33 * big), mt.dark, Vector3(0, 0, -sx * 18))
	# sac de propulseurs dorsal : deux tuyères orientées vers le bas
	var bx := 0.32 if m.cls != "heavy" else 0.42
	PS1.part(m.reactor, "box", Vector3(bx * 2.6, 0.45, 0.35), Vector3(0, -0.2, -0.32), mt.dark)
	for x in [-bx, bx]:
		PS1.part(m.reactor, "box", Vector3(0.28, 0.5, 0.3), Vector3(x, -0.4, -0.45), mt.c2, Vector3(25, 0, 0))
		PS1.part(m.reactor, "cyl", Vector3(0.11, 0.08, 0), Vector3(x, -0.66, -0.56), mt.glow, Vector3(25, 0, 0))
	# trappe de cockpit inclinée et prises d'air latérales sur le torse
	var fz := 0.62 if fam in ["therm", "tank"] else 0.48
	PS1.part(m.chest, "box", Vector3(0.62, 0.32, 0.12), Vector3(0, 0.42, fz - 0.02), mt.c2, Vector3(-28, 0, 0))
	PS1.part(m.chest, "box", Vector3(0.4, 0.04, 0.03), Vector3(0, 0.33, fz + 0.06), mt.glow, Vector3(-28, 0, 0))
	var tw := 0.62 if fam not in ["therm", "tank"] else 0.85
	for x in [-1.0, 1.0]:
		PS1.part(m.torso, "box", Vector3(0.16, 0.36, 0.42), Vector3(x * tw, 0.95, 0.12), mt.dark)
		for i in 3:
			PS1.part(m.torso, "box", Vector3(0.18, 0.03, 0.36), Vector3(x * tw, 0.84 + i * 0.1, 0.12), mt.steel)
	# jambes : plaque de cuisse extérieure, genouillère en pointe
	for leg in [m.leg_l, m.leg_r]:
		var sx := signf(leg.position.x)
		PS1.part(leg, "box", Vector3(0.08, 0.6, leg_w * 1.2), Vector3(sx * leg_w * 0.62, -0.38, 0.0), mt.c1)
	for knee in [m.knee_l, m.knee_r]:
		PS1.part(knee, "prism", Vector3(leg_w * 1.05, 0.34, 0.2), Vector3(0, 0.02, leg_w * 0.72), mt.c1)
		# patin de sustentation sous chaque pied : carénage + tuyère lumineuse vers le sol
		var fy := -0.86 if m.cls == "striker" else -0.7
		PS1.part(knee, "box", Vector3(leg_w * 1.5, 0.18, leg_w * 2.4), Vector3(0, fy, 0.08), mt.c2)
		PS1.part(knee, "box", Vector3(leg_w * 1.3, 0.08, leg_w * 0.5), Vector3(0, fy + 0.05, leg_w * 1.25 + 0.08), mt.dark)
		PS1.part(knee, "cyl", Vector3(leg_w * 0.55, 0.06, 0), Vector3(0, fy - 0.1, -0.05), mt.dark)
		PS1.part(knee, "cyl", Vector3(leg_w * 0.42, 0.04, 0), Vector3(0, fy - 0.13, -0.05), mt.glow)
		PS1.part(knee, "cyl", Vector3(leg_w * 0.3, 0.04, 0), Vector3(0, fy - 0.12, leg_w * 0.9), mt.glow)
	# équipement des nouvelles classes
	match m.cls:
		"hunter":
			for x in [-0.55, 0.55]:
				PS1.part(m.reactor, "box", Vector3(0.6, 0.55, 0.7), Vector3(x, 0.75, 0.0), mt.c1)
				for k in 4:
					PS1.part(m.reactor, "cyl", Vector3(0.08, 0.04, 0), Vector3(x - 0.15 + (k % 2) * 0.3, 0.75 + (k / 2) * 0.22 - 0.1, 0.36), mt.glow, Vector3(90, 0, 0))
		"tesla":
			# tambours de munitions et mitrailleuses d'épaule
			for x in [-0.4, 0.4]:
				PS1.part(m.reactor, "cyl", Vector3(0.32, 0.5, 0), Vector3(x, 0.7, -0.1), mt.c2, Vector3(0, 0, 90))
				PS1.part(m.reactor, "box", Vector3(0.14, 0.14, 0.9), Vector3(x, 1.15, 0.2), mt.dark)
		"breacher":
			# grand bouclier rangé dans le dos
			PS1.part(m.reactor, "box", Vector3(1.3, 1.8, 0.14), Vector3(0, 0.6, -0.45), mt.c2)
			PS1.part(m.reactor, "box", Vector3(1.2, 0.1, 0.16), Vector3(0, 1.0, -0.46), mt.glow)
		"warden":
			# casier à obus dans le dos
			PS1.part(m.reactor, "box", Vector3(0.9, 0.8, 0.5), Vector3(0, 0.6, -0.25), mt.c2)
			for k in 4:
				PS1.part(m.reactor, "cyl", Vector3(0.09, 0.5, 0), Vector3(-0.3 + k * 0.2, 1.1, -0.25), mt.steel)
		"ronin":
			# fourreau de katana dans le dos
			PS1.part(m.reactor, "box", Vector3(0.1, 2.0, 0.16), Vector3(0.1, 0.6, -0.3), mt.dark, Vector3(0, 0, -35))
			PS1.part(m.reactor, "box", Vector3(0.12, 0.4, 0.2), Vector3(0.65, 1.4, -0.3), mt.c2, Vector3(0, 0, -35))
		"reaper":
			# bande de munitions vers la mitrailleuse
			for k in 5:
				PS1.part(m.torso, "box", Vector3(0.12, 0.08, 0.2), Vector3(0.4 + k * 0.12, 0.6 - k * 0.05, -0.3), mt.steel)
		"spectre":
			# capteurs de camouflage sur les épaules et le dos
			for x in [-0.4, 0.4]:
				PS1.part(m.reactor, "box", Vector3(0.12, 0.7, 0.4), Vector3(x, 0.6, -0.15), mt.dark)
				PS1.part(m.reactor, "box", Vector3(0.13, 0.5, 0.06), Vector3(x, 0.6, 0.06), mt.glow)
		"lancer":
			PS1.part(m.reactor, "box", Vector3(0.08, 1.2, 0.08), Vector3(-0.35, 1.1, -0.1), mt.steel, Vector3(-10, 0, 0))
		"titan":
			for arm in [m.arm_l, m.arm_r]:
				var sx := signf(arm.position.x)
				PS1.part(arm, "box", Vector3(0.8, 0.5, 0.9), Vector3(sx * 0.15, 0.4, 0), mt.c2)
	if m.data.has("scale"):
		m.model.scale = Vector3.ONE * float(m.data.scale)
	# têtes-capteurs selon la classe
	var h := m.head
	match m.cls:
		"brawler":
			# tête plate et large, oeil unique
			PS1.part(h, "box", Vector3(0.75, 0.16, 0.4), Vector3(0, 0.16, -0.02), mt.c1)
			PS1.part(h, "cyl", Vector3(0.09, 0.06, 0), Vector3(0.12, 0.0, 0.26), mt.glow, Vector3(90, 0, 0))
		"striker":
			# ailettes de capteur en V
			for x in [-1, 1]:
				PS1.part(h, "box", Vector3(0.04, 0.4, 0.06), Vector3(x * 0.12, 0.28, 0.12), mt.c1, Vector3(0, 0, -x * 30))
		"gunner":
			# capteurs de joue
			for x in [-1, 1]:
				PS1.part(h, "box", Vector3(0.12, 0.2, 0.3), Vector3(x * 0.31, -0.02, 0.05), mt.dark)
				PS1.part(h, "box", Vector3(0.04, 0.06, 0.03), Vector3(x * 0.31, 0.0, 0.21), mt.glow)
		"assault":
			PS1.part(h, "box", Vector3(0.5, 0.05, 0.3), Vector3(0, 0.26, 0.1), mt.c2)

## Lame secondaire qui sort du moignon du bras armé (ou bras-lame organique).
static func blade(parent: Node3D, m: Mech, organic: bool) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var mat := _mat(m, m.data.glow if not organic else m.data.color2, "flesh" if organic else "metal", 0.8 if not organic else 0.0)
	var steel := _mat(m, Color(0.8, 0.8, 0.85), "metal", 0.3)
	if organic:
		PS1.part(n, "box", Vector3(0.25, 0.9, 0.25), Vector3(0, -0.45, 0), mat)
		PS1.part(n, "prism", Vector3(0.25, 1.4, 0.18), Vector3(0, -1.5, 0), mat, Vector3(180, 0, 0))
	else:
		PS1.part(n, "box", Vector3(0.18, 0.4, 0.18), Vector3(0, -0.2, 0), steel)
		PS1.part(n, "box", Vector3(0.05, 1.2, 0.15), Vector3(0, -1.0, 0), steel)
		PS1.part(n, "box", Vector3(0.06, 1.1, 0.03), Vector3(0, -1.0, 0.09), mat)
	return n


static func mt_glow_hack(m: Mech) -> ShaderMaterial:
	return _mat(m, m.data.glow, "metal", 1.4)


static func _shoulder(arm: Node3D, fam: String, mt: Dictionary) -> void:
	match fam:
		"tank":
			PS1.part(arm, "cyl", Vector3(0.45, 0.55, 0), Vector3(0, 0.05, 0), mt.c1, Vector3(0, 0, 90))
			PS1.part(arm, "box", Vector3(0.8, 0.12, 0.7), Vector3(0, 0.35, 0), mt.dark)
		"siege":
			PS1.part(arm, "box", Vector3(0.4, 0.4, 0.45), Vector3.ZERO, mt.c2)
		"knight":
			PS1.part(arm, "sphere", Vector3(0.32, 0.5, 0), Vector3(0, 0.05, 0), mt.c1)
			PS1.part(arm, "box", Vector3(0.5, 0.08, 0.45), Vector3(0, 0.3, 0), mt.c2)
		"bio":
			PS1.part(arm, "box", Vector3(0.32, 0.32, 0.34), Vector3.ZERO, mt.c2)
		"elec":
			PS1.part(arm, "box", Vector3(0.3, 0.3, 0.3), Vector3.ZERO, mt.c2)
			PS1.part(arm, "cyl", Vector3(0.17, 0.08, 0), Vector3(0, -0.25, 0), mt.glow)
		"therm": PS1.part(arm, "box", Vector3(0.55, 0.5, 0.55), Vector3.ZERO, mt.c2)
		"mil":
			PS1.part(arm, "box", Vector3(0.42, 0.38, 0.42), Vector3.ZERO, mt.c2)
			PS1.part(arm, "box", Vector3(0.48, 0.08, 0.46), Vector3(0, 0.22, 0), mt.dark)


static func _melee_arm(m: Mech, a: Node3D, mt: Dictionary) -> void:
	var w := 0.28 if m.id != "therm" else 0.38
	if m.cls in ["brawler", "titan"]:
		w *= 1.3
	elif m.cls == "heavy":
		w = 0.42
	PS1.part(a, "box", Vector3(w, 0.95, w), Vector3(0, -0.55, 0), mt.c1)
	# main de soutien : elle vient saisir l'arme à deux mains
	PS1.part(a, "box", Vector3(w * 1.3, 0.36, w * 1.35), Vector3(0, -1.15, 0.02), mt.dark)
	PS1.part(a, "box", Vector3(w * 1.15, 0.2, w * 0.5), Vector3(0, -1.4, w * 0.45), mt.c2)
	PS1.part(a, "box", Vector3(w * 1.2, 0.05, 0.05), Vector3(0, -1.05, w * 0.7), mt.glow)


## Lame montée sur l'avant-bras, pointe vers le bas (vers l'avant en garde) :
## garde en croix, poignée, lame épaisse avec gorge sombre, tranchant clair
## biseauté sur l'avant, contre-tranchant et pointe en biseau.
static func _sword(m: Mech, a: Node3D, mt: Dictionary, length: float, width: float, y0: float, thrust: bool) -> void:
	var edge := _mat(m, Color(0.92, 0.94, 1.0), "metal", 0.35)
	var th := maxf(0.05, width * 0.22)
	# garde et poignée
	PS1.part(a, "box", Vector3(th * 3.2, 0.14, width * 2.4 + 0.12), Vector3(0, y0, width * 0.3), mt.dark)
	PS1.part(a, "box", Vector3(th * 3.4, 0.05, width * 2.0), Vector3(0, y0 - 0.08, width * 0.3), mt.glow)
	PS1.part(a, "box", Vector3(th * 2.0, 0.3, th * 2.0), Vector3(0, y0 + 0.2, 0.0), mt.c2)
	var top := y0 - 0.08
	var mid := top - length * 0.5
	# lame (acier), gorge sombre des deux côtés, tranchant clair devant, dos
	PS1.part(a, "box", Vector3(th, length, width), Vector3(0, mid, width * 0.5), mt.steel)
	for sx in [-1, 1]:
		PS1.part(a, "box", Vector3(0.02, length * 0.72, width * 0.18), Vector3(sx * th * 0.5, mid + length * 0.1, width * 0.42), mt.dark)
	PS1.part(a, "box", Vector3(th * 0.55, length - 0.1, width * 0.2), Vector3(0, mid + 0.05, width + width * 0.1), edge)
	PS1.part(a, "box", Vector3(th * 1.15, length * 0.85, 0.05), Vector3(0, mid + length * 0.07, 0.0), mt.c2)
	# pointe : biseau (estoc = pointe longue et fine)
	var tip := 0.6 if thrust else 0.42
	PS1.part(a, "prism", Vector3(th, tip, width * 1.2), Vector3(0, top - length - tip * 0.5, width * 0.6), mt.steel, Vector3(180, 0, 0))
	PS1.part(a, "prism", Vector3(th * 0.55, tip * 0.9, width * 0.3), Vector3(0, top - length - tip * 0.45, width * 1.08), edge, Vector3(180, 0, 0))


## Canon détaillé le long de l'avant-bras : tube, manchon de refroidissement
## ajouré, frein de bouche à fentes. Purement visuel (la bouche de tir garde
## muzzle_len).
static func _barrel(a: Node3D, mt: Dictionary, r: float, y_top: float, length: float, z: float, brake := true) -> void:
	PS1.part(a, "cyl", Vector3(r, length, 0), Vector3(0, y_top - length * 0.5, z), mt.steel)
	var sh := length * 0.45
	PS1.part(a, "box", Vector3(r * 2.6, sh, r * 2.6), Vector3(0, y_top - sh * 0.5, z), mt.dark)
	for k in 3:
		for sx in [-1, 1]:
			PS1.part(a, "box", Vector3(0.02, sh * 0.14, r * 1.2), Vector3(sx * r * 1.32, y_top - sh * (0.22 + k * 0.28), z), mt.glow)
	if brake:
		var yb := y_top - length - r * 0.6
		PS1.part(a, "box", Vector3(r * 2.8, r * 1.6, r * 2.8), Vector3(0, yb, z), mt.dark)
		for sx in [-1, 1]:
			PS1.part(a, "box", Vector3(r * 1.2, r * 0.3, r * 2.2), Vector3(sx * r * 1.9, yb + r * 0.3, z), mt.steel)
			PS1.part(a, "box", Vector3(r * 1.2, r * 0.3, r * 2.2), Vector3(sx * r * 1.9, yb - r * 0.4, z), mt.steel)


## Gros poing mécanique (Brawler) : bloc, phalanges, jointures lumineuses.
static func _fist(a: Node3D, w: float, mt: Dictionary) -> void:
	PS1.part(a, "box", Vector3(w * 1.5, 0.35, w * 1.5), Vector3(0, -1.08, 0), mt.dark)
	PS1.part(a, "box", Vector3(w * 2.0, 0.55, w * 1.9), Vector3(0, -1.5, 0.02), mt.c2)
	for i in 4:
		PS1.part(a, "box", Vector3(w * 0.42, 0.18, 0.12), Vector3(-w * 0.72 + i * w * 0.48, -1.72, w * 0.95), mt.steel)
	PS1.part(a, "box", Vector3(w * 1.7, 0.08, 0.06), Vector3(0, -1.45, w * 1.0), mt.glow)


static func _gun_arm(m: Mech, a: Node3D, mt: Dictionary) -> void:
	var w := 0.26 if m.id != "therm" else 0.36
	if m.id == "tank":
		w = 0.4
	PS1.part(a, "box", Vector3(w, 0.8, w), Vector3(0, -0.45, 0), mt.c1)
	m.muzzle_len = 1.3
	if _two_hand(m, a, mt):
		return
	match m.cls:
		"spectre":
			# fusil à rafale fin, silencieux et viseur
			PS1.part(a, "box", Vector3(0.3, 0.8, 0.34), Vector3(0, -1.05, 0), mt.dark)
			PS1.part(a, "cyl", Vector3(0.12, 1.0, 0), Vector3(0, -1.9, 0.03), mt.c2)
			PS1.part(a, "cyl", Vector3(0.06, 0.2, 0), Vector3(0, -2.4, 0.03), mt.dark)
			PS1.part(a, "box", Vector3(0.1, 0.18, 0.1), Vector3(0, -1.1, 0.24), mt.glow)
			PS1.part(a, "cyl", Vector3(0.07, 0.5, 0), Vector3(0, -1.1, 0.3), mt.dark)
			m.muzzle_len = 2.3
			return
		"reaper":
			# mitrailleuse rotative : barillet de six canons
			PS1.part(a, "box", Vector3(0.45, 0.7, 0.45), Vector3(0, -1.05, 0), mt.dark)
			for k in 6:
				var an := k * TAU / 6.0
				PS1.part(a, "cyl", Vector3(0.05, 1.0, 0), Vector3(cos(an) * 0.13, -1.85, sin(an) * 0.13), mt.steel)
			PS1.part(a, "cyl", Vector3(0.2, 0.08, 0), Vector3(0, -2.3, 0), mt.dark)
			PS1.part(a, "cyl", Vector3(0.2, 0.08, 0), Vector3(0, -1.6, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.3, 0.5, 0.3), Vector3(0.32, -1.0, -0.05), mt.c2)
			m.muzzle_len = 2.35
			return
		"lancer":
			# fusil de précision géant, sa seule arme : crosse calée dans l'épaule,
			# boîtier massif, chargeur, lunette, bipied replié, canon de 4 m
			PS1.part(a, "box", Vector3(0.36, 0.9, 0.5), Vector3(0, 0.15, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.5, 1.3, 0.6), Vector3(0, -1.05, 0.02), mt.c2)
			PS1.part(a, "box", Vector3(0.52, 0.1, 0.62), Vector3(0, -0.55, 0.02), mt.glow)
			PS1.part(a, "box", Vector3(0.3, 0.55, 0.36), Vector3(0, -0.95, -0.45), mt.dark)
			# poignée avant : la main gauche vient la saisir
			PS1.part(a, "box", Vector3(0.16, 0.3, 0.28), Vector3(-0.05, -1.35, -0.42), mt.c1)
			a.set_meta("grip", Vector3(-0.1, -1.3, -0.45))
			PS1.part(a, "box", Vector3(0.18, 0.42, 0.1), Vector3(0.22, -1.05, -0.2), mt.steel)
			# lunette sur rail
			PS1.part(a, "box", Vector3(0.1, 1.1, 0.06), Vector3(0, -1.1, 0.36), mt.dark)
			PS1.part(a, "cyl", Vector3(0.13, 1.0, 0), Vector3(0, -1.1, 0.52), mt.c1)
			PS1.part(a, "cyl", Vector3(0.1, 0.06, 0), Vector3(0, -1.62, 0.52), mt.glow)
			_barrel(a, mt, 0.12, -1.7, 3.3, 0.02)
			# bipied replié le long du canon
			for sx in [-1, 1]:
				PS1.part(a, "box", Vector3(0.05, 1.2, 0.05), Vector3(sx * 0.2, -2.7, -0.18), mt.steel)
			m.muzzle_len = 5.2
			return
		"hunter":
			PS1.part(a, "box", Vector3(0.42, 0.9, 0.42), Vector3(0, -1.1, 0), mt.c1)
			PS1.part(a, "cyl", Vector3(0.1, 0.4, 0), Vector3(0, -1.75, 0.05), mt.steel)
			m.muzzle_len = 1.9
			return
		"tesla":
			# fusil à pompe automatique : deux gros canons et tambour
			PS1.part(a, "box", Vector3(0.38, 0.8, 0.38), Vector3(0, -1.05, 0), mt.dark)
			PS1.part(a, "cyl", Vector3(0.24, 0.3, 0), Vector3(0, -1.2, 0.2), mt.c2, Vector3(90, 0, 0))
			for x in [-0.11, 0.11]:
				PS1.part(a, "cyl", Vector3(0.09, 0.8, 0), Vector3(x, -1.8, 0), mt.steel)
				PS1.part(a, "cyl", Vector3(0.11, 0.1, 0), Vector3(x, -2.18, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.42, 0.14, 0.2), Vector3(0, -1.5, 0), mt.dark)
			m.muzzle_len = 2.1
			return
		"breacher":
			# canon flak large à bouche évasée
			PS1.part(a, "box", Vector3(0.55, 0.9, 0.55), Vector3(0, -1.1, 0), mt.c1)
			PS1.part(a, "box", Vector3(0.65, 0.3, 0.65), Vector3(0, -1.7, 0), mt.dark)
			m.muzzle_len = 1.9
			return
		"warden":
			# obusier court : tube épais et chargeur latéral
			PS1.part(a, "box", Vector3(0.4, 0.8, 0.4), Vector3(0, -1.05, 0), mt.c1)
			PS1.part(a, "box", Vector3(0.2, 0.45, 0.35), Vector3(0.3, -1.0, -0.05), mt.dark)
			PS1.part(a, "cyl", Vector3(0.24, 0.5, 0), Vector3(0, -1.65, 0), mt.steel)
			m.muzzle_len = 1.8
			return
		"ronin":
			# lanceur de lames discret sur l'avant-bras
			PS1.part(a, "box", Vector3(0.26, 0.7, 0.3), Vector3(0, -1.0, 0.04), mt.dark)
			for k in 3:
				PS1.part(a, "box", Vector3(0.04, 0.3, 0.08), Vector3(-0.08 + k * 0.08, -1.4, 0.14), mt.steel)
			m.muzzle_len = 1.5
			return
		"titan":
			# cloueuse énorme à chargeur tambour
			PS1.part(a, "box", Vector3(0.6, 1.0, 0.6), Vector3(0, -1.15, 0), mt.c1)
			PS1.part(a, "cyl", Vector3(0.3, 0.3, 0), Vector3(0.35, -1.0, 0), mt.dark, Vector3(0, 0, 90))
			PS1.part(a, "cyl", Vector3(0.1, 0.5, 0), Vector3(0, -1.9, 0), mt.steel)
			m.muzzle_len = 2.1
			return
		"gunner":
			# avant-bras-canon blindé, chargeur intégré sur le côté
			PS1.part(a, "box", Vector3(0.4, 1.0, 0.45), Vector3(0, -1.15, 0.02), mt.c1)
			PS1.part(a, "box", Vector3(0.42, 0.12, 0.47), Vector3(0, -0.75, 0.02), mt.dark)
			_barrel(a, mt, 0.11, -1.62, 0.6, 0.05)
			PS1.part(a, "box", Vector3(0.2, 0.5, 0.25), Vector3(-0.28, -1.1, 0.0), mt.c2)
			PS1.part(a, "box", Vector3(0.08, 0.55, 0.1), Vector3(0, -1.05, 0.3), mt.dark)
			PS1.part(a, "box", Vector3(0.06, 0.35, 0.06), Vector3(0.22, -1.2, 0.2), mt.glow)
			m.muzzle_len = 2.35
			return
		"striker":
			# lame d'estoc : longue pointe d'acier sur l'avant-bras droit
			PS1.part(a, "box", Vector3(0.3, 0.6, 0.34), Vector3(0, -1.0, 0), mt.c1)
			_sword(m, a, mt, 2.1, 0.16, -1.35, true)
			for i in 2:
				PS1.part(a, "box", Vector3(0.32, 0.04, 0.36), Vector3(0, -0.85 - i * 0.2, 0), mt.glow)
			m.muzzle_len = 1.5
			return
		"assault":
			# fusil intégré : canon long le long de l'avant-bras, garde blindée
			PS1.part(a, "box", Vector3(0.34, 0.85, 0.38), Vector3(0, -1.05, 0), mt.c1)
			PS1.part(a, "box", Vector3(0.36, 0.3, 0.4), Vector3(0, -0.8, 0), mt.c2)
			PS1.part(a, "cyl", Vector3(0.08, 0.9, 0), Vector3(0, -1.85, 0.1), mt.steel)
			PS1.part(a, "box", Vector3(0.05, 0.5, 0.05), Vector3(0, -1.2, 0.22), mt.glow)
			m.muzzle_len = 2.3
			return
		"heavy":
			# le bras EST le canon : fût énorme et frein de bouche
			PS1.part(a, "cyl", Vector3(0.36, 0.9, 0), Vector3(0, -1.1, 0), mt.dark)
			for k in 3:
				PS1.part(a, "cyl", Vector3(0.38, 0.06, 0), Vector3(0, -0.8 - k * 0.25, 0), mt.steel)
			_barrel(a, mt, 0.2, -1.55, 0.8, 0.0)
			PS1.part(a, "box", Vector3(0.3, 0.45, 0.3), Vector3(0.4, -0.95, -0.05), mt.c1)
			m.muzzle_len = 2.6
			return
		"brawler":
			_fist(a, w * 1.3, mt)
			for x in [-0.09, 0.09]:
				PS1.part(a, "cyl", Vector3(0.08, 0.7, 0), Vector3(x, -1.25, 0.32), mt.steel)
			PS1.part(a, "box", Vector3(0.3, 0.12, 0.12), Vector3(0, -1.55, 0.32), mt.glow)
			m.muzzle_len = 1.6
		"gunner":
			PS1.part(a, "box", Vector3(0.26, 0.85, 0.4), Vector3(0, -1.05, 0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.12, 0.9, 0.12), Vector3(0, -1.85, 0.05), mt.steel)
			PS1.part(a, "box", Vector3(0.1, 0.35, 0.12), Vector3(0, -0.95, 0.32), mt.steel)
			PS1.part(a, "box", Vector3(0.08, 0.25, 0.15), Vector3(0, -1.1, -0.25), mt.glow)
			PS1.part(a, "box", Vector3(0.18, 0.3, 0.25), Vector3(0, -1.3, 0.3), mt.c2)
			m.muzzle_len = 2.3
		"striker":
			PS1.part(a, "box", Vector3(0.18, 0.4, 0.22), Vector3(0, -0.95, 0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.08, 0.3, 0.08), Vector3(0, -1.3, 0.05), mt.steel)
			PS1.part(a, "box", Vector3(0.05, 0.9, 0.12), Vector3(0.12, -1.25, -0.05), mt.steel)
			PS1.part(a, "box", Vector3(0.06, 0.06, 0.06), Vector3(0, -1.0, 0.18), mt.glow)
			m.muzzle_len = 1.5
		"assault":
			PS1.part(a, "box", Vector3(0.22, 0.7, 0.35), Vector3(0, -1.0, 0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.1, 0.6, 0.1), Vector3(0, -1.55, 0.05), mt.steel)
			PS1.part(a, "box", Vector3(0.08, 0.2, 0.15), Vector3(0, -1.0, 0.25), mt.glow)
			m.muzzle_len = 1.9
		"vanguard":
			PS1.part(a, "box", Vector3(1.3, 0.15, 1.6), Vector3(0, -1.0, 0.0), mt.c2)
			PS1.part(a, "box", Vector3(1.0, 0.17, 0.1), Vector3(0, -1.0, 0.0), mt.glow)
			PS1.part(a, "box", Vector3(0.1, 0.17, 1.2), Vector3(0, -1.0, 0.0), mt.dark)
			m.muzzle_len = 1.0
		"sniper":
			PS1.part(a, "box", Vector3(0.25, 0.6, 0.3), Vector3(0, -0.95, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.08, 2.0, 0.08), Vector3(0, -2.1, 0), mt.steel)
			PS1.part(a, "box", Vector3(0.18, 0.2, 0.18), Vector3(0, -3.1, 0), mt.dark)
			for i in 4:
				PS1.part(a, "box", Vector3(0.14, 0.05, 0.14), Vector3(0, -1.4 - i * 0.35, 0), mt.glow)
			m.muzzle_len = 3.2
		"heavy":
			PS1.part(a, "cyl", Vector3(0.3, 0.5, 0), Vector3(0, -1.0, 0), mt.dark)
			for i in 6:
				var ang := i * TAU / 6.0
				PS1.part(a, "cyl", Vector3(0.05, 1.2, 0), Vector3(cos(ang) * 0.16, -1.7, sin(ang) * 0.16), mt.steel)
			PS1.part(a, "cyl", Vector3(0.24, 0.08, 0), Vector3(0, -2.2, 0), mt.glow)
			PS1.part(a, "box", Vector3(0.4, 0.4, 0.3), Vector3(0.3, -0.9, -0.1), mt.c2)
			m.muzzle_len = 2.3
		"recon":
			PS1.part(a, "box", Vector3(0.2, 0.5, 0.2), Vector3(0, -0.95, 0), mt.dark)
			PS1.part(a, "cyl", Vector3(0.22, 0.06, 0.1), Vector3(0, -1.25, 0), mt.glow)
			m.muzzle_len = 1.4
		"artillery":
			PS1.part(a, "box", Vector3(0.6, 0.9, 0.6), Vector3(0, -1.1, 0), mt.c2)
			for x in [-0.15, 0.15]:
				for z in [-0.15, 0.15]:
					PS1.part(a, "box", Vector3(0.14, 0.05, 0.14), Vector3(x, -1.56, z), mt.glow)
			m.muzzle_len = 1.6


## Main qui serre la poignée.
static func _hand(a: Node3D, y: float, mt: Dictionary, z := 0.0) -> void:
	PS1.part(a, "box", Vector3(0.34, 0.3, 0.34), Vector3(0, y, z), mt.dark)
	PS1.part(a, "box", Vector3(0.36, 0.08, 0.2), Vector3(0, y - 0.05, z + 0.17), mt.c2)


## Une seule grosse arme par classe, tenue à deux mains : la main gauche vient
## saisir le point "grip" (méta du bras). grip_melee : elle la garde aussi
## pendant les coups (arme de corps à corps). La bouche de tir (muzzle_len)
## ne change pas : la simulation reste la même.
static func _two_hand(m: Mech, a: Node3D, mt: Dictionary) -> bool:
	var edge := _mat(m, Color(0.92, 0.94, 1.0), "metal", 0.35)
	match m.cls:
		"titan":
			# énorme épée-tronçonneuse : moteur, poignée, guide-chaîne et dents
			_hand(a, -0.95, mt)
			PS1.part(a, "cyl", Vector3(0.11, 0.9, 0), Vector3(0, -1.3, 0), mt.c1)
			PS1.part(a, "box", Vector3(0.75, 0.75, 0.9), Vector3(0, -1.95, 0.1), mt.dark)
			PS1.part(a, "box", Vector3(0.78, 0.1, 0.92), Vector3(0, -1.7, 0.1), mt.glow)
			PS1.part(a, "cyl", Vector3(0.1, 0.5, 0), Vector3(0.42, -1.85, -0.2), mt.steel, Vector3(0, 0, 90))
			PS1.part(a, "cyl", Vector3(0.12, 0.25, 0), Vector3(0.7, -1.85, -0.2), mt.c2, Vector3(0, 0, 90))
			var bl := 3.4
			var top := -2.3
			PS1.part(a, "box", Vector3(0.18, bl, 0.85), Vector3(0, top - bl * 0.5, 0.15), mt.steel)
			PS1.part(a, "box", Vector3(0.2, bl * 0.8, 0.25), Vector3(0, top - bl * 0.45, 0.15), mt.dark)
			PS1.part(a, "cyl", Vector3(0.43, 0.18, 0), Vector3(0, top - bl, 0.15), mt.steel, Vector3(0, 0, 90))
			var n := int(bl / 0.28)
			for k in n:
				var y := top - 0.15 - k * 0.28
				PS1.part(a, "box", Vector3(0.24, 0.14, 0.12), Vector3(0, y, 0.64), edge if k % 2 == 0 else mt.dark)
				PS1.part(a, "box", Vector3(0.24, 0.14, 0.12), Vector3(0, y, -0.34), edge if k % 2 == 1 else mt.dark)
			for k in 3:
				PS1.part(a, "box", Vector3(0.22, 0.04, 0.6), Vector3(0, top - 0.6 - k * 1.0, 0.15), mt.glow)
			a.set_meta("grip", Vector3(0, -1.5, 0))
			a.set_meta("grip_melee", true)
			m.muzzle_len = 2.1
		"vanguard":
			# espadon à deux mains : longue fusée, garde en croix, lame large
			_hand(a, -0.95, mt)
			PS1.part(a, "cyl", Vector3(0.08, 0.9, 0), Vector3(0, -1.35, 0), mt.c2)
			PS1.part(a, "cyl", Vector3(0.14, 0.14, 0), Vector3(0, -0.85, 0), mt.dark)
			_sword(m, a, mt, 3.0, 0.46, -1.85, false)
			a.set_meta("grip", Vector3(0, -1.5, 0))
			a.set_meta("grip_melee", true)
			m.muzzle_len = 1.0
		"striker":
			# lance d'estoc : hampe et longue pointe
			_hand(a, -0.95, mt)
			PS1.part(a, "cyl", Vector3(0.07, 2.0, 0), Vector3(0, -1.6, 0), mt.c2)
			for k in 3:
				PS1.part(a, "cyl", Vector3(0.09, 0.06, 0), Vector3(0, -1.1 - k * 0.6, 0), mt.glow)
			_sword(m, a, mt, 2.2, 0.18, -2.6, true)
			a.set_meta("grip", Vector3(0, -1.75, 0))
			a.set_meta("grip_melee", true)
			m.muzzle_len = 1.5
		"ronin":
			# nodachi : longue poignée tressée, garde ronde, lame fine
			_hand(a, -0.95, mt)
			for k in 6:
				PS1.part(a, "box", Vector3(0.14, 0.16, 0.14), Vector3(0, -1.1 - k * 0.15, 0), mt.dark if k % 2 == 0 else mt.c2, Vector3(0, 45 * (k % 2), 0))
			PS1.part(a, "cyl", Vector3(0.26, 0.05, 0), Vector3(0, -2.0, 0.05), mt.steel)
			_sword(m, a, mt, 3.1, 0.22, -2.05, true)
			a.set_meta("grip", Vector3(0, -1.6, 0))
			a.set_meta("grip_melee", true)
			m.muzzle_len = 1.5
		"brawler":
			# marteau-pilon : manche, tête à pistons, canons de pompe dans la tête
			_hand(a, -0.95, mt)
			PS1.part(a, "cyl", Vector3(0.1, 1.9, 0), Vector3(0, -1.75, 0), mt.c2)
			PS1.part(a, "box", Vector3(0.95, 0.85, 1.5), Vector3(0, -2.9, 0.15), mt.dark)
			PS1.part(a, "box", Vector3(1.0, 0.12, 1.55), Vector3(0, -2.55, 0.15), mt.glow)
			for z in [-0.35, 0.65]:
				PS1.part(a, "cyl", Vector3(0.2, 0.5, 0), Vector3(0, -2.9, z), mt.steel, Vector3(90, 0, 0))
			for x in [-0.15, 0.15]:
				PS1.part(a, "cyl", Vector3(0.08, 0.3, 0), Vector3(x, -3.4, 0.15), mt.steel)
			a.set_meta("grip", Vector3(0, -1.7, 0))
			a.set_meta("grip_melee", true)
			m.muzzle_len = 1.6
		"reaper":
			# mitrailleuse rotative portée : poignée de transport, poignée avant
			PS1.part(a, "box", Vector3(0.55, 1.0, 0.6), Vector3(0, -1.15, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.12, 0.7, 0.12), Vector3(0, -1.15, 0.45), mt.steel)
			PS1.part(a, "box", Vector3(0.35, 0.5, 0.35), Vector3(0.42, -1.05, -0.05), mt.c2)
			for k in 6:
				var an := k * TAU / 6.0
				PS1.part(a, "cyl", Vector3(0.06, 1.4, 0), Vector3(cos(an) * 0.16, -2.35, sin(an) * 0.16), mt.steel)
			for y in [-1.8, -2.6, -3.0]:
				PS1.part(a, "cyl", Vector3(0.24, 0.08, 0), Vector3(0, y, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.16, 0.35, 0.2), Vector3(0, -1.8, -0.4), mt.c1)
			a.set_meta("grip", Vector3(0, -1.8, -0.45))
			m.muzzle_len = 2.35
		"gunner":
			# fusil d'assaut lourd : crosse, boîtier, chargeur, canon long
			PS1.part(a, "box", Vector3(0.34, 0.8, 0.46), Vector3(0, 0.1, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.44, 1.2, 0.52), Vector3(0, -1.05, 0.02), mt.c2)
			PS1.part(a, "box", Vector3(0.3, 0.6, 0.3), Vector3(0, -1.2, -0.42), mt.dark, Vector3(-15, 0, 0))
			PS1.part(a, "box", Vector3(0.08, 0.8, 0.08), Vector3(0, -1.05, 0.32), mt.steel)
			PS1.part(a, "box", Vector3(0.1, 0.12, 0.1), Vector3(0, -0.8, 0.38), mt.glow)
			PS1.part(a, "box", Vector3(0.16, 0.3, 0.24), Vector3(0, -1.75, -0.32), mt.c1)
			_barrel(a, mt, 0.1, -1.65, 1.5, 0.02)
			a.set_meta("grip", Vector3(0, -1.8, -0.35))
			m.muzzle_len = 2.35
		"assault":
			# fusil à baïonnette : fusil court et lame sous le canon
			PS1.part(a, "box", Vector3(0.3, 0.7, 0.42), Vector3(0, 0.05, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.4, 1.1, 0.48), Vector3(0, -1.0, 0.02), mt.c2)
			PS1.part(a, "box", Vector3(0.26, 0.45, 0.28), Vector3(0, -1.1, -0.38), mt.dark)
			PS1.part(a, "box", Vector3(0.16, 0.3, 0.22), Vector3(0, -1.65, -0.3), mt.c1)
			_barrel(a, mt, 0.09, -1.55, 1.1, 0.05, false)
			PS1.part(a, "box", Vector3(0.05, 1.3, 0.16), Vector3(0, -2.5, -0.12), edge)
			PS1.part(a, "prism", Vector3(0.05, 0.35, 0.16), Vector3(0, -3.3, -0.12), edge, Vector3(180, 0, 0))
			a.set_meta("grip", Vector3(0, -1.7, -0.32))
			m.muzzle_len = 2.3
		"artillery":
			# lance-roquettes d'épaule : quatre tubes, viseur, poignées
			PS1.part(a, "box", Vector3(0.8, 3.2, 0.8), Vector3(0, -1.0, 0.1), mt.c2)
			for x in [-0.2, 0.2]:
				for z in [-0.1, 0.3]:
					PS1.part(a, "cyl", Vector3(0.15, 0.08, 0), Vector3(x, -2.62, z), mt.dark)
					PS1.part(a, "cyl", Vector3(0.09, 0.1, 0), Vector3(x, -2.66, z), mt.glow)
			for y in [0.3, -1.0, -2.3]:
				PS1.part(a, "box", Vector3(0.84, 0.12, 0.84), Vector3(0, y, 0.1), mt.dark)
			PS1.part(a, "box", Vector3(0.1, 0.4, 0.25), Vector3(0.45, -1.2, 0.3), mt.steel)
			PS1.part(a, "box", Vector3(0.18, 0.35, 0.22), Vector3(0, -1.6, -0.42), mt.c1)
			a.set_meta("grip", Vector3(0, -1.65, -0.48))
			m.muzzle_len = 1.6
		"hunter":
			# carabine de traque : lunette, antenne des drones
			PS1.part(a, "box", Vector3(0.3, 0.7, 0.42), Vector3(0, 0.05, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.38, 1.0, 0.46), Vector3(0, -1.0, 0.02), mt.c1)
			PS1.part(a, "box", Vector3(0.24, 0.45, 0.26), Vector3(0, -1.05, -0.36), mt.dark)
			PS1.part(a, "cyl", Vector3(0.1, 0.7, 0), Vector3(0, -1.0, 0.42), mt.c2)
			PS1.part(a, "box", Vector3(0.04, 0.6, 0.04), Vector3(0.22, -0.7, 0.3), mt.glow, Vector3(20, 0, 0))
			PS1.part(a, "box", Vector3(0.16, 0.3, 0.22), Vector3(0, -1.6, -0.3), mt.c2)
			_barrel(a, mt, 0.08, -1.5, 1.2, 0.05)
			a.set_meta("grip", Vector3(0, -1.7, -0.32))
			m.muzzle_len = 1.9
		"tesla":
			# fusil à pompe de combat : tambour, deux gros canons, pompe
			PS1.part(a, "box", Vector3(0.3, 0.7, 0.42), Vector3(0, 0.05, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.46, 0.9, 0.5), Vector3(0, -0.95, 0.02), mt.c1)
			PS1.part(a, "cyl", Vector3(0.32, 0.36, 0), Vector3(0, -1.1, -0.3), mt.c2, Vector3(90, 0, 0))
			for x in [-0.12, 0.12]:
				PS1.part(a, "cyl", Vector3(0.1, 1.4, 0), Vector3(x, -2.05, 0.08), mt.steel)
				PS1.part(a, "cyl", Vector3(0.12, 0.1, 0), Vector3(x, -2.72, 0.08), mt.dark)
			PS1.part(a, "box", Vector3(0.42, 0.4, 0.3), Vector3(0, -1.75, -0.1), mt.dark)
			a.set_meta("grip", Vector3(0, -1.75, -0.32))
			m.muzzle_len = 2.1
		"breacher":
			# canon flak porté : fût épais, bouche évasée, poignée latérale
			PS1.part(a, "box", Vector3(0.6, 1.2, 0.65), Vector3(0, -1.1, 0), mt.c1)
			PS1.part(a, "cyl", Vector3(0.26, 1.1, 0), Vector3(0, -2.2, 0), mt.steel)
			PS1.part(a, "box", Vector3(0.75, 0.35, 0.75), Vector3(0, -2.85, 0), mt.dark)
			PS1.part(a, "box", Vector3(0.78, 0.06, 0.78), Vector3(0, -2.7, 0), mt.glow)
			PS1.part(a, "box", Vector3(0.14, 0.5, 0.14), Vector3(-0.45, -1.7, 0), mt.c2)
			a.set_meta("grip", Vector3(-0.45, -1.75, 0))
			m.muzzle_len = 1.9
		"warden":
			# lance-grenades à barillet : gros tambour, tube court et épais
			PS1.part(a, "box", Vector3(0.3, 0.6, 0.42), Vector3(0, 0.05, -0.05), mt.dark)
			PS1.part(a, "cyl", Vector3(0.4, 0.6, 0), Vector3(0, -1.1, 0), mt.c2)
			for k in 6:
				var an := k * TAU / 6.0
				PS1.part(a, "cyl", Vector3(0.09, 0.62, 0), Vector3(cos(an) * 0.24, -1.1, sin(an) * 0.24), mt.dark)
			PS1.part(a, "cyl", Vector3(0.24, 1.0, 0), Vector3(0, -1.9, 0), mt.steel)
			PS1.part(a, "cyl", Vector3(0.27, 0.1, 0), Vector3(0, -2.4, 0), mt.glow)
			PS1.part(a, "box", Vector3(0.16, 0.3, 0.22), Vector3(0, -1.65, -0.36), mt.c1)
			a.set_meta("grip", Vector3(0, -1.7, -0.4))
			m.muzzle_len = 1.8
		"heavy":
			# canon lourd porté à bras : fût énorme, frettes, frein de bouche
			PS1.part(a, "cyl", Vector3(0.34, 1.0, 0), Vector3(0, -1.1, 0), mt.dark)
			for k in 3:
				PS1.part(a, "cyl", Vector3(0.36, 0.06, 0), Vector3(0, -0.8 - k * 0.3, 0), mt.steel)
			_barrel(a, mt, 0.22, -1.6, 1.3, 0.0)
			PS1.part(a, "box", Vector3(0.14, 0.45, 0.14), Vector3(-0.42, -1.6, 0), mt.c2)
			PS1.part(a, "box", Vector3(0.3, 0.45, 0.3), Vector3(0.4, -1.0, -0.05), mt.c1)
			a.set_meta("grip", Vector3(-0.42, -1.65, 0))
			m.muzzle_len = 2.6
		"spectre":
			# fusil de bataille silencieux : long silencieux, lunette
			PS1.part(a, "box", Vector3(0.26, 0.7, 0.38), Vector3(0, 0.05, -0.05), mt.dark)
			PS1.part(a, "box", Vector3(0.32, 1.1, 0.4), Vector3(0, -1.0, 0.02), mt.c1)
			PS1.part(a, "box", Vector3(0.2, 0.45, 0.24), Vector3(0, -1.05, -0.32), mt.dark)
			PS1.part(a, "cyl", Vector3(0.08, 0.6, 0), Vector3(0, -1.0, 0.36), mt.c2)
			PS1.part(a, "cyl", Vector3(0.07, 0.8, 0), Vector3(0, -1.95, 0.03), mt.steel)
			PS1.part(a, "cyl", Vector3(0.13, 0.9, 0), Vector3(0, -2.75, 0.03), mt.dark)
			PS1.part(a, "box", Vector3(0.14, 0.28, 0.2), Vector3(0, -1.6, -0.28), mt.c2)
			PS1.part(a, "box", Vector3(0.06, 0.06, 0.06), Vector3(0, -0.7, 0.32), mt.glow)
			a.set_meta("grip", Vector3(0, -1.7, -0.3))
			m.muzzle_len = 2.3
		"lancer":
			return false
		_:
			return false
	return true


## Détails mécaniques industriels : axes d'articulation, vérins, câbles,
## boulons, prises d'air. Accrochés aux pièces détachables (ils partent avec).
static func _mechanics(m: Mech, mt: Dictionary, leg_w: float, sh_x: float) -> void:
	var fam: String = m.data.get("shape", m.id)
	for side in [m.leg_l, m.leg_r]:
		# axe de hanche, vérin de cuisse (fourreau + tige chromée)
		PS1.part(side, "cyl", Vector3(leg_w * 0.42, leg_w * 1.5, 0), Vector3.ZERO, mt.dark, Vector3(0, 0, 90))
		PS1.part(side, "cyl", Vector3(0.075, 0.4, 0), Vector3(0, -0.22, leg_w * 0.72), mt.dark)
		PS1.part(side, "cyl", Vector3(0.04, 0.32, 0), Vector3(0, -0.58, leg_w * 0.7), mt.steel)
		# câble de la hanche au genou
		PS1.part(side, "box", Vector3(0.05, 0.75, 0.05), Vector3(leg_w * 0.55 * signf(side.position.x), -0.4, -leg_w * 0.45), Color_cable(m))
	for knee in [m.knee_l, m.knee_r]:
		# axe de genou bien visible + vérin de mollet
		PS1.part(knee, "cyl", Vector3(leg_w * 0.34, leg_w * 1.45, 0), Vector3(0, 0, 0.0), mt.steel, Vector3(0, 0, 90))
		PS1.part(knee, "cyl", Vector3(0.06, 0.38, 0), Vector3(0, -0.28, -leg_w * 0.62), mt.dark)
		if m.cls == "striker":
			# jambe articulée : éperon arrière et propulseur de mollet
			PS1.part(knee, "prism", Vector3(leg_w * 0.6, 0.45, 0.3), Vector3(0, -0.45, -leg_w * 0.9), mt.c2, Vector3(-150, 0, 0))
			PS1.part(knee, "cyl", Vector3(0.09, 0.12, 0), Vector3(0, -0.15, -leg_w * 0.95), mt.glow, Vector3(90, 0, 0))
	for arm in [m.arm_l, m.arm_r]:
		# rotule d'épaule et vérin de bras
		PS1.part(arm, "cyl", Vector3(0.16, 0.5, 0), Vector3(0, -0.05, 0), mt.steel, Vector3(0, 0, 90))
		PS1.part(arm, "cyl", Vector3(0.055, 0.45, 0), Vector3(0, -0.45, -0.2), mt.dark)
		PS1.part(arm, "box", Vector3(0.04, 0.6, 0.04), Vector3(0.12 * signf(arm.position.x), -0.4, -0.18), Color_cable(m))
	# câbles du réacteur vers les épaules (sur le torse : partent avec lui)
	for x in [-1.0, 1.0]:
		for k in 3:
			var t := float(k) / 3.0
			var p := Vector3(lerpf(x * 0.3, x * (sh_x - 0.2), t), 1.05 + sin(t * PI) * 0.12, -0.42 + t * 0.1)
			PS1.part(m.torso, "box", Vector3(0.36, 0.06, 0.06), p, Color_cable(m), Vector3(0, 0, -x * (20.0 - t * 40.0)))
	# boulons et prise d'air sur le plastron
	for bx in [-0.35, 0.35]:
		for by in [-0.15, 0.25]:
			PS1.part(m.chest, "box", Vector3(0.06, 0.06, 0.06), Vector3(bx, by, 0.6 if fam in ["therm", "tank"] else 0.45), mt.steel)
	for i in 3:
		PS1.part(m.torso, "box", Vector3(0.5, 0.04, 0.06), Vector3(0, 0.25 + i * 0.09, -0.48), mt.dark)


static var _cable_mat: ShaderMaterial


static func Color_cable(m: Mech) -> ShaderMaterial:
	if _cable_mat == null:
		_cable_mat = PS1.material(Color(0.12, 0.11, 0.1), "joint")
	return _cable_mat
