class_name MechData
## Familles (technologie, passif, spéciale, look) x classes (rôle, armement),
## et parties destructibles du mecha.

const FAMILIES := ["bio", "elec", "therm"]
const CLASSES := ["assault", "vanguard", "sniper", "heavy", "recon", "artillery"]

const FAMILY := {
	"bio": {
		"name": "BIOMECANIQUE",
		"short": "BIO",
		"style": "Predateur : agressif, imprevisible",
		"desc": "Armure organique : -10% degats.\nSe regenere apres 3 s au calme.\nVole la vie au corps a corps.",
		"special_name": "SACRIFICE",
		"special_desc": "Sacrifie 12% de sa structure :\nfrenesie 6 s, melee +60%,\nun bras-lame repousse.",
		"special_cd": 12.0,
		"hp": 1250.0,
		"speed": 11.5,
		"jump": 13.0,
		"dashes": 2,
		"dash_speed": 34.0,
		"armor": 0.1,
		"regen": 30.0,
		"lifesteal": 0.3,
		"effect": "POISON",
		"color": Color(0.55, 0.62, 0.32),
		"color2": Color(0.72, 0.38, 0.42),
		"glow": Color(0.55, 1.0, 0.25),
		"tex": "flesh",
	},
	"elec": {
		"name": "ELECTRIQUE",
		"short": "ELEC",
		"style": "Rapide, precis, technique",
		"desc": "Propulseurs : le plus rapide,\nun dash de plus. Ses tirs\nperturbent les systemes ennemis.",
		"special_name": "BROUILLAGE IEM",
		"special_desc": "Paralyse et brouille 3,5 s :\nni dash, ni speciale,\nni rechargement, radar HS.",
		"special_cd": 11.0,
		"hp": 1050.0,
		"speed": 13.5,
		"jump": 14.0,
		"dashes": 3,
		"dash_speed": 40.0,
		"armor": 0.0,
		"regen": 0.0,
		"lifesteal": 0.0,
		"effect": "BROUILLAGE",
		"color": Color(0.78, 0.8, 0.88),
		"color2": Color(0.18, 0.22, 0.4),
		"glow": Color(0.35, 0.9, 1.0),
		"tex": "panel",
	},
	"therm": {
		"name": "THERMIQUE",
		"short": "THERM",
		"style": "Puissance et resistance",
		"desc": "Blindage lourd : -20% degats.\nChaleur > 60% : degats +30%.\nA 100% : surchauffe.",
		"special_name": "LANCE-FLAMMES",
		"special_desc": "Jet de flammes 2 s, courte\nportee. Enflamme l'ennemi\nmais fait grimper la chaleur.",
		"special_cd": 8.0,
		"hp": 1450.0,
		"speed": 10.0,
		"jump": 12.0,
		"dashes": 2,
		"dash_speed": 31.0,
		"armor": 0.2,
		"regen": 0.0,
		"lifesteal": 0.0,
		"effect": "BRULURE",
		"color": Color(0.42, 0.36, 0.34),
		"color2": Color(0.75, 0.42, 0.12),
		"glow": Color(1.0, 0.45, 0.1),
		"tex": "panel",
	},
}

const CLASS := {
	"assault": {
		"name": "ASSAULT", "role": "Combat polyvalent", "arms": "Fusil + epee",
		"hp": 1.0, "speed": 1.0, "dashes": 0,
		"weapon": "rifle", "mag": 6, "shot_cd": 0.17, "reload": 1.8, "recoil": 3.0, "heat": 9.0,
		"melee_dmg": [50.0, 50.0, 95.0], "melee_range": 3.3, "lunge": 11.0, "pref_range": 11.0,
		"bars": {"BLINDAGE": 3, "VITESSE": 3, "MELEE": 3, "TIR": 3},
	},
	"vanguard": {
		"name": "VANGUARD", "role": "Corps-a-corps", "arms": "Lames + bouclier",
		"hp": 1.15, "speed": 1.05, "dashes": 0,
		"weapon": "shield", "mag": 0, "shot_cd": 0.0, "reload": 1.0, "recoil": 0.0, "heat": 0.0,
		"melee_dmg": [62.0, 62.0, 120.0], "melee_range": 3.6, "lunge": 15.0, "pref_range": 4.0,
		"bars": {"BLINDAGE": 4, "VITESSE": 4, "MELEE": 5, "TIR": 0},
	},
	"sniper": {
		"name": "SNIPER", "role": "Longue distance", "arms": "Railgun",
		"hp": 0.8, "speed": 1.0, "dashes": 0,
		"weapon": "rail", "mag": 1, "shot_cd": 0.2, "reload": 2.3, "recoil": 13.0, "heat": 35.0,
		"melee_dmg": [32.0, 32.0, 60.0], "melee_range": 3.0, "lunge": 8.0, "pref_range": 24.0,
		"bars": {"BLINDAGE": 1, "VITESSE": 3, "MELEE": 1, "TIR": 5},
	},
	"heavy": {
		"name": "HEAVY", "role": "Tank / soutien", "arms": "Mitrailleuse",
		"hp": 1.35, "speed": 0.82, "dashes": -1,
		"weapon": "minigun", "mag": 32, "shot_cd": 0.075, "reload": 3.2, "recoil": 1.0, "heat": 3.0,
		"melee_dmg": [70.0, 70.0, 130.0], "melee_range": 3.4, "lunge": 9.0, "pref_range": 12.0,
		"bars": {"BLINDAGE": 5, "VITESSE": 1, "MELEE": 4, "TIR": 4},
	},
	"recon": {
		"name": "RECON", "role": "Reconnaissance", "arms": "Drones",
		"hp": 0.85, "speed": 1.15, "dashes": 1,
		"weapon": "drone", "mag": 2, "shot_cd": 0.6, "reload": 4.0, "recoil": 2.5, "heat": 15.0,
		"melee_dmg": [40.0, 40.0, 75.0], "melee_range": 3.1, "lunge": 12.0, "pref_range": 16.0,
		"bars": {"BLINDAGE": 2, "VITESSE": 5, "MELEE": 2, "TIR": 3},
	},
	"artillery": {
		"name": "ARTILLERY", "role": "Suppression", "arms": "Mortiers x3",
		"hp": 1.1, "speed": 0.9, "dashes": 0,
		"weapon": "mortar", "mag": 2, "shot_cd": 0.9, "reload": 3.4, "recoil": 8.0, "heat": 25.0,
		"melee_dmg": [55.0, 55.0, 100.0], "melee_range": 3.3, "lunge": 9.0, "pref_range": 20.0,
		"bars": {"BLINDAGE": 3, "VITESSE": 2, "MELEE": 3, "TIR": 4},
	},
}

## Parties : [part de la structure totale, nom, conséquence si détruite]
const PARTS := {
	"head": [0.2, "TETE", "RADAR ET VISEE PERTURBES"],
	"arm_l": [0.25, "BRAS G", "MELEE PERDUE : COUPS DE PIED"],
	"arm_r": [0.25, "BRAS D", "LAME SECONDAIRE SORTIE (TIR)"],
	"leg_l": [0.3, "JAMBE G", "MOBILITE REDUITE"],
	"leg_r": [0.3, "JAMBE D", "MOBILITE REDUITE"],
	"torso": [0.45, "TORSE", "BLINDAGE REDUIT"],
	"reactor": [0.3, "REACTEUR", "ENERGIE LIMITEE : ECONOMISEZ"],
}


static func make(fam: String, cls: String) -> Dictionary:
	var f: Dictionary = FAMILY[fam]
	var c: Dictionary = CLASS[cls]
	var d := f.duplicate(true)
	for k in c:
		d[k] = c[k]
	d["family_name"] = f.name
	d["class_title"] = c.name
	d["name"] = "%s %s" % [f.short, c.name]
	d["hp"] = f.hp * c.hp
	d["speed"] = f.speed * c.speed
	d["dashes"] = maxi(1, f.dashes + c.dashes)
	return d
