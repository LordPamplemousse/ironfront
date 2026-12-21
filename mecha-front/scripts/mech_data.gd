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
	d["mass"] = f.mass * c.mass
	return d
