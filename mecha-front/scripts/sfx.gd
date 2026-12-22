class_name Sfx
extends Node
## Bruitages synthétisés au lancement (8 bits, 11 kHz : bien crasseux).

const RATE := 11025
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var _next := 0
var db_offset := 0.0
var vol_db := 0.0


func _ready() -> void:
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	# Tirs : échantillons graves (20, 30 et 70 mm)
	for g in ["gun20", "gun30", "gun70", "gun_sg", "launch"]:
		var path := "res://audio/sfx/%s.wav" % g
		if ResourceLoader.exists(path):
			sounds[g] = load(path)
	# nom : [durée, fréq début, fréq fin, bruit 0..1, onde (0 carré, 1 dent de scie, 2 sinus), volume]
	var defs := {
		"swing": [0.12, 900.0, 250.0, 0.7, 1, 0.5],
		"hit": [0.16, 220.0, 60.0, 0.6, 0, 0.9],
		"hit_big": [0.32, 160.0, 40.0, 0.7, 0, 1.0],
		"dash": [0.14, 300.0, 1400.0, 0.8, 1, 0.45],
		"jump": [0.12, 250.0, 700.0, 0.1, 0, 0.35],
		"land": [0.1, 120.0, 50.0, 0.8, 0, 0.4],
		"slide": [0.3, 500.0, 300.0, 1.0, 1, 0.35],
		"acid": [0.3, 500.0, 70.0, 0.6, 1, 0.9],
		"zap": [0.09, 1800.0, 900.0, 0.4, 0, 0.35],
		"rail": [0.4, 2600.0, 90.0, 0.55, 0, 1.0],
		"reload": [0.28, 250.0, 900.0, 0.3, 0, 0.6],
		"clack": [0.1, 180.0, 90.0, 0.95, 0, 0.7],
		"rocket": [0.4, 220.0, 50.0, 0.9, 1, 1.0],
		"boom": [0.6, 90.0, 25.0, 0.95, 0, 1.0],
		"hook": [0.2, 200.0, 900.0, 0.3, 1, 0.6],
		"emp": [0.55, 1600.0, 80.0, 0.3, 0, 0.8],
		"charge": [0.5, 80.0, 300.0, 0.9, 1, 0.8],
		"overheat": [0.6, 700.0, 200.0, 0.6, 2, 0.6],
		"ko": [1.0, 400.0, 30.0, 0.5, 0, 1.0],
		"menu": [0.06, 700.0, 900.0, 0.0, 0, 0.35],
		"ok": [0.2, 500.0, 1200.0, 0.0, 0, 0.45],
		"fight": [0.5, 150.0, 600.0, 0.3, 1, 0.8],
		"step": [0.22, 70.0, 28.0, 0.75, 0, 1.0],
		"parry": [0.35, 2400.0, 1900.0, 0.25, 0, 0.9],
		"guard": [0.12, 600.0, 300.0, 0.7, 0, 0.7],
		"stagger": [0.5, 300.0, 60.0, 0.5, 1, 0.9],
	}
	for k in defs:
		sounds[k] = _make(defs[k])
	# Bruitages lourds (échantillons) : remplacent les versions synthétisées
	for k in ["jump", "dash", "land", "hit", "hit_big", "boom", "ko", "rocket", "stagger", "clack", "reload", "guard"]:
		var sp := "res://audio/sfx/%s.wav" % k
		if ResourceLoader.exists(sp):
			sounds[k] = load(sp)
	# Clic métallique des menus (échantillon) : remplace les bips synthétisés
	if ResourceLoader.exists("res://audio/sfx/click.wav"):
		var ck: AudioStream = load("res://audio/sfx/click.wav")
		sounds["menu"] = ck
		sounds["ok"] = ck


func _make(d: Array) -> AudioStreamWAV:
	var dur: float = d[0]
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n)
	var phase := 0.0
	var noise := 0.0
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / n
		var f := lerpf(d[1], d[2], t)
		phase = fmod(phase + f / RATE, 1.0)
		var w := 0.0
		match int(d[4]):
			0: w = 1.0 if phase < 0.5 else -1.0
			1: w = phase * 2.0 - 1.0
			2: w = sin(phase * TAU)
		if i % 3 == 0:
			noise = rng.randf_range(-1.0, 1.0)
		var s := lerpf(w, noise, d[3])
		var env := minf(1.0, t * 40.0) * pow(1.0 - t, 1.6)
		var v := clampf(s * env * d[5], -1.0, 1.0)
		data[i] = int(v * 127.0) & 0xFF
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_8_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	return st


func play(name: String, _at := Vector3.ZERO, db := 0.0) -> void:
	if not sounds.has(name):
		return
	var p := players[_next]
	_next = (_next + 1) % players.size()
	p.stream = sounds[name]
	p.volume_db = db - 6.0 + db_offset + vol_db
	p.pitch_scale = randf_range(0.92, 1.08)
	p.play()
