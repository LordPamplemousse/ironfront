class_name MechData
## Réglages des mechas, lus dans res://data/mechs.json (familles, classes,
## pièces destructibles, jauge d'énergie). On équilibre en modifiant ce
## fichier, sans toucher au code.

const PATH := "res://data/mechs.json"

static var DB: Dictionary = _load()
static var FAMILIES: Array = DB.families_order
static var CLASSES: Array = DB.classes_order
static var FAMILY: Dictionary = DB.families
static var CLASS: Dictionary = DB.classes
## Pièces : [part de la structure totale, nom, conséquence si détruite]
static var PARTS: Dictionary = DB.parts
static var ENERGY: Dictionary = DB.energy
## Corps à corps : temps de l'attaque lourde, de la charge, de la projection, de la garde
static var COMBAT: Dictionary = DB.combat


static func _load() -> Dictionary:
	var txt := FileAccess.get_file_as_string(PATH)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("MechData : impossible de lire %s" % PATH)
		return {}
	# Couleurs : [r, g, b] dans le fichier -> Color
	for f in d.families.values():
		for k in ["color", "color2", "glow"]:
			var a: Array = f[k]
			f[k] = Color(a[0], a[1], a[2])
	# Les nombres entiers du JSON arrivent en float : on rétablit ceux qui servent d'entiers
	for c in d.classes.values():
		c.mag = int(c.mag)
		for b in c.bars:
			c.bars[b] = int(c.bars[b])
	return d


## Châssis d'une classe (forme, passif, spéciale). Chaque classe a le sien.
static func frame_of(cls: String) -> String:
	return str(CLASS[cls].get("frame", FAMILIES[0]))


## Multiplicateur global de blindage : plus il est grand, plus un mecha met
## de temps à tomber (time to kill), pour toutes les classes à la fois.
const TTK := 1.5
## Rythme global : vitesse au sol, dash et saut (le saut garde sa hauteur,
## mais monte et retombe plus vite avec la gravité plus forte).
const PACE := 1.617
const JUMP_PACE := 1.12


static func make(fam: String, cls: String) -> Dictionary:
	var c: Dictionary = CLASS[cls]
	if c.has("frame"):
		fam = c.frame
	var f: Dictionary = FAMILY[fam]
	var d := f.duplicate(true)
	for k in c:
		d[k] = c[k]
	d["family_name"] = f.name
	d["class_title"] = c.name
	d["name"] = c.name if c.has("frame") else "%s %s" % [f.short, c.name]
	d["hp"] = f.hp * c.hp * TTK
	d["speed"] = f.speed * c.speed * PACE
	if d.has("dash_speed"):
		d["dash_speed"] = float(d.dash_speed) * 1.562
	if d.has("jump"):
		d["jump"] = float(d.jump) * JUMP_PACE
	d["mass"] = f.mass * c.mass
	return d
