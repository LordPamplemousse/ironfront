extends Node
## DEADFRAME : menus, écran partagé, caméras, manches et interface.

const ROUND_TIME := 99.0
const WINS_NEEDED := 2
## Objectifs de match : manches gagnantes, ou nombre de destructions (avec réapparition).
const GOALS := [["manches", 2], ["manches", 3], ["manches", 5], ["kills", 5], ["kills", 10], ["kills", 15], ["kills", 20], ["kills", 30]]
## Durées de match en secondes (0 = illimité).
const TIMES := [0, 120, 180, 300, 480, 600, 900]
const RESPAWN_TICKS := 180
const P_COLORS := [Color(1.0, 0.6, 0.15), Color(0.3, 0.8, 1.0), Color(0.5, 1.0, 0.4), Color(1.0, 0.45, 0.85), Color(1.0, 0.92, 0.3)]
const DIFF_NAMES := ["FACILE", "NORMALE", "DIFFICILE"]
const DIFF_LEVEL := [0.15, 0.55, 0.95]
const GAME_VERSION := "1.54"
const MENU := ["solo", "versus", "online", "diff", "volume", "music", "sfx", "sens", "full", "controls", "quit", "options", "back", "p2", "p3", "p4", "pixels"]
## Menu principal court ; les réglages sont dans un écran OPTIONS à part.
const MAIN_IDS := ["play", "train", "garage", "system", "quit"]
## Sous-menus du menu principal (le reste du jeu est rangé ici)
const SUB_IDS := {
	"play": ["solo", "versus", "online", "back"],
	"train": ["range", "tuto", "defis", "back"],
	"system": ["options", "controls", "back"],
}
const MENU_NAMES := {"play": "JOUER", "train": "ENTRAINEMENT", "system": "SYSTEME", "solo": "SOLO", "tuto": "TUTORIEL", "range": "STAND DE TIR", "garage": "HANGAR", "defis": "DEFIS", "versus": "ECRAN SCINDE", "online": "EN LIGNE", "options": "REGLAGES", "controls": "COMMANDES", "quit": "QUITTER", "back": "RETOUR"}
## ÉCRAN SCINDÉ : nombre de joueurs sur la même machine
const SPLIT_IDS := ["p2", "p3", "p4", "back"]
const OPT_IDS := ["volume", "music", "sfx", "sens", "pixels", "full", "back"]
const SETTING_IDS := ["volume", "music", "sfx", "sens", "pixels", "full"]
const MAIN_DESC := {
	"play": "Solo, ecran scinde ou en ligne.",
	"train": "Stand de tir, tutoriel et defis.",
	"system": "Reglages et commandes.",
	"solo": "Un joueur contre l'IA.",
	"tuto": "Apprendre les bases en 2 minutes.",
	"range": "S'entrainer sur des cibles, avec le compteur de degats.",
	"garage": "Les mechas suspendus : stats, armes et demonstration des attaques.",
	"defis": "Relever des defis pour gagner des stickers.",
	"versus": "Deux joueurs sur le meme ecran (clavier ou manettes).",
	"online": "Combat en ligne : reseau local (LAN), adresse IP ou Steam.",
	"options": "Volume, musique, visee, pixels, plein ecran.",
	"controls": "Voir et modifier les touches.",
	"quit": "Quitter le jeu.",
	"diff": "Niveau de l'IA en solo.",
	"volume": "Volume general (sons).",
	"music": "Volume de la musique.",
	"sfx": "Volume des effets : tirs, impacts, menus.",
	"sens": "Sensibilite de la visee a la souris et au stick.",
	"full": "Plein ecran ou fenetre (F11).",
	"pixels": "Taille des pixels de la 3D : fin, moyen ou fort (PS1).",
	"back": "Revenir au menu precedent.",
}
const VIRTUAL_H := 270.0 # l'interface est pensée en 480x270 puis agrandie (texte net)
const SHRINK_NAMES := ["FIN", "MOYEN", "FORT"]
var SHRINK := 1 # la 3D est rendue en basse résolution (look PS1) : 1 fin, 2 moyen, 3 fort

var world: Node3D
var arena: Arena
var fx: Fx
var sfx: Sfx
var view_root: Control
var ui: Control
var font: Font
var mechs: Array[Mech] = []
var views := []

var mode := "title" # title, controls, select, intro, fight, ko, result
var mode_t := 0.0
var versus := false
var difficulty := 1
var menu_i := 0
var sel := [[0, 0], [0, 1], [0, 4], [0, 2], [0, 6]] # [inutilisé (ancienne famille), classe] par joueur
var ready_p := [false, false, false, false, false]
var ai_pick := [0, 0]
var ai_picks := [0, 1, 2, 3, 6] # classe des IA, par place
var n_fighters := 2 # 2 à 5 mechas : chacun pour soi
var title_sub := "" # sous-menu ouvert sur l'écran titre ("" = menu principal)
var arena_id := 7 # arène choisie au hangar (Arena.NAMES) : CIRCUIT par défaut
## Peinture par joueur : [palette, numéro (-1 = celui de la classe), emblème]
const PAINTS := [["ORIGINE", null],
	["ACIER", [Color(0.5, 0.52, 0.55), Color(0.22, 0.23, 0.25)]],
	["DESERT", [Color(0.72, 0.6, 0.38), Color(0.4, 0.33, 0.22)]],
	["NUIT", [Color(0.17, 0.18, 0.21), Color(0.08, 0.08, 0.1)]],
	["SANG", [Color(0.55, 0.1, 0.08), Color(0.18, 0.16, 0.16)]],
	["NEIGE", [Color(0.82, 0.83, 0.82), Color(0.35, 0.37, 0.4)]],
	["JUNGLE", [Color(0.3, 0.38, 0.2), Color(0.18, 0.2, 0.12)]],
	["SECURITE", [Color(0.95, 0.55, 0.08), Color(0.15, 0.15, 0.15)]],
	["OR", [Color(0.8, 0.62, 0.2), Color(0.25, 0.2, 0.12)]]]
## Peinture de chaque joueur : [palette, numéro, sticker torse, sticker épaule, sticker jambe]
## [palette, numéro, sticker torse, sticker épaule, sticker jambe, couleur 1, couleur 2, néons]
## (couleurs : -1 = celles de la palette)
var paints := [[0, -1, 0, 0, 0, -1, -1, 0], [0, -1, 0, 0, 0, -1, -1, 0], [0, -1, 0, 0, 0, -1, -1, 0], [0, -1, 0, 0, 0, -1, -1, 0], [0, -1, 0, 0, 0, -1, -1, 0]]
## Nuancier de l'atelier
const SWATCH := [["GRIS", Color(0.5, 0.52, 0.55)], ["ANTHRACITE", Color(0.2, 0.21, 0.24)], ["NOIR", Color(0.08, 0.08, 0.1)],
	["BLANC", Color(0.85, 0.86, 0.85)], ["SABLE", Color(0.72, 0.6, 0.38)], ["KAKI", Color(0.42, 0.44, 0.26)],
	["OLIVE", Color(0.3, 0.38, 0.2)], ["ROUILLE", Color(0.5, 0.25, 0.12)], ["ROUGE", Color(0.6, 0.1, 0.08)],
	["ORANGE", Color(0.95, 0.5, 0.1)], ["JAUNE", Color(0.95, 0.8, 0.15)], ["BLEU", Color(0.15, 0.3, 0.6)],
	["MARINE", Color(0.1, 0.14, 0.28)], ["CYAN", Color(0.1, 0.6, 0.7)], ["VIOLET", Color(0.4, 0.2, 0.55)], ["ROSE", Color(0.85, 0.35, 0.6)]]
const GLOWS := [["ORIGINE", null], ["CYAN", Color(0.2, 0.85, 1.0)], ["ROUGE", Color(1.0, 0.15, 0.1)], ["VERT", Color(0.3, 1.0, 0.35)],
	["AMBRE", Color(1.0, 0.6, 0.1)], ["VIOLET", Color(0.7, 0.3, 1.0)], ["ROSE", Color(1.0, 0.3, 0.75)], ["BLANC", Color(0.95, 0.95, 1.0)]]
const ATELIER_ROWS := ["PALETTE", "COULEUR 1", "COULEUR 2", "NEONS", "NUMERO", "STICKER TORSE", "STICKER EPAULE", "STICKER JAMBE", "TERMINER"]
var atelier_p := -1 # joueur dont l'atelier est ouvert
var atelier_i := 0
var teams := false # 4 mechas : 2 contre 2 (J1 + J3 contre J2 + J4)
var hud_px := Vector2.ZERO # décalage (pixels) de la vue en cours de dessin
var events := [["", 0.0], ["", 0.0], ["", 0.0], ["", 0.0], ["", 0.0]] # message de démembrement par joueur
var wins := [0, 0, 0, 0, 0]
var round_n := 1
var timer := ROUND_TIME
var fighting := false
var message := ""
var sub_message := ""
var msg_t := 0.0
var paused := false
var pause_page := "" # menu pause : "" (liste), "options" ou "controls"
var pause_i := 0
const PAUSE_IDS := ["resume", "hangar", "options", "controls", "title"]
const PAUSE_NAMES := {"resume": "REPRENDRE", "hangar": "CHANGER DE MECHA", "options": "OPTIONS", "controls": "COMMANDES", "title": "QUITTER AU MENU"}
var hp_show := [1.0, 1.0, 1.0, 1.0, 1.0]
var chain := [0, 0, 0, 0, 0]
var chain_t := [0.0, 0.0, 0.0, 0.0, 0.0]
var last_winner := -1
var goal_i := 0
var time_i := 0
var match_left := 0 # images restantes avant la fin du temps (0 = pas de limite)
var respawn := [0, 0, 0, 0, 0] # images avant réapparition (mode kills)
var ko_ticks := 0
var _axis_latch := {}
# Simulation à pas fixe
const TICK_RATE := 60
const INTRO_TICKS := 78
const KO_TICKS := 170
var rng := RandomNumberGenerator.new() # aléatoire de la simulation (graine par manche)
var match_seed := 0
var tick := 0 # images depuis le début de la manche
var freeze := 0
# Enregistrement / rejeu des commandes
var recording := false
var rec := {}
var replay := {}
# Réglages (sauvegardés)
var volume := 5
var sens := 5
var fullscreen := true
# Interface : échelle et zones cliquables
var k := 1.0
var hits := [] # [Rect2, String action]
var mouse_v := Vector2(-100, -100)
# Commande choisie par joueur dans le hangar : -1 = auto, 0 = clavier + souris,
# 1 = clavier droit, 2 + k = manette k + 1
var dev_sel := [-1, -1, -1, -1, -1]
var pad_used := false # la manette sert : le curseur de la souris est masqué
var pad_ptr_t := 0.0 # pointeur à la manette (stick droit) visible quelques secondes
var ui_size := Vector2(400, 225)


func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	arena = Arena.new()
	world.add_child(arena)
	fx = Fx.new()
	world.add_child(fx)
	sfx = Sfx.new()
	add_child(sfx)
	_start_music()
	net = Net.new()
	add_child(net)
	net.connected.connect(_on_net_connected)
	net.disconnected.connect(_on_net_lost)
	net.message.connect(_on_net_message)
	view_root = Control.new()
	view_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_root)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_draw_ui)
	get_viewport().size_changed.connect(_layout_views)
	_load_settings()
	_go_title()


func _load_settings() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		volume = int(c.get_value("audio", "volume", 5))
		music_vol = int(c.get_value("audio", "music", 6))
		sfx_vol = int(c.get_value("audio", "sfx", 8))
		sens = int(c.get_value("input", "sens", 5))
		SHRINK = clampi(int(c.get_value("video", "pixels_v2", 1)), 1, 3)
		fullscreen = bool(c.get_value("video", "fullscreen", true))
		ip_text = str(c.get_value("net", "ip", ""))
		if int(c.get_value("input", "binds_v", 0)) == 2: # v2 : boutons de souris inclus
			PlayerInput.binds_from_save(c.get_value("input", "binds", null))
		PlayerInput.pads_from_save(c.get_value("input", "pads", null))
		var pv = c.get_value("player", "paints", null)
		if typeof(pv) == TYPE_ARRAY and pv.size() >= 4:
			for i in mini(pv.size(), 5):
				if typeof(pv[i]) == TYPE_ARRAY and pv[i].size() >= 3:
					paints[i] = _paint_from(pv[i])
		goal_i = clampi(int(c.get_value("match", "goal", 0)), 0, GOALS.size() - 1)
		time_i = clampi(int(c.get_value("match", "time", 0)), 0, TIMES.size() - 1)
		var pr = c.get_value("player", "challenges", null)
		if typeof(pr) == TYPE_DICTIONARY:
			for key in pr:
				prog[str(key)] = float(pr[key])
	_apply_settings()


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "volume", volume)
	c.set_value("audio", "music", music_vol)
	c.set_value("audio", "sfx", sfx_vol)
	c.set_value("input", "sens", sens)
	c.set_value("video", "pixels_v2", SHRINK)
	c.set_value("video", "fullscreen", fullscreen)
	c.set_value("net", "ip", ip_text)
	c.set_value("input", "binds", PlayerInput.binds_to_save())
	c.set_value("input", "binds_v", 2)
	c.set_value("input", "pads", PlayerInput.pads_to_save())
	c.set_value("player", "paints", paints)
	c.set_value("player", "challenges", prog)
	c.set_value("match", "goal", goal_i)
	c.set_value("match", "time", time_i)
	c.save("user://settings.cfg")


var music_vol := 6
var sfx_vol := 8
var ambience: AudioStreamPlayer
var music: AudioStreamPlayer


var music_menu: AudioStream
var music_fight: AudioStream
var music_fights: Array = [] # musiques de combat, une par match à tour de rôle
var fight_track := -1


func _load_mp3(path: String) -> AudioStreamMP3:
	var st: AudioStreamMP3 = null
	if ResourceLoader.exists(path):
		# version exportée : le MP3 est une ressource importée
		st = load(path) as AudioStreamMP3
	if st == null and FileAccess.file_exists(path):
		st = AudioStreamMP3.new()
		st.data = FileAccess.get_file_as_bytes(path)
	if st:
		st.loop = true
	return st


## Musiques en boucle : une pour les menus, une pour les combats.
func _start_music() -> void:
	music_menu = _load_mp3("res://audio/music.mp3")
	for pth in ["res://audio/music_fight4.mp3"]:
		var ms := _load_mp3(pth)
		if ms:
			music_fights.append(ms)
	if not music_fights.is_empty():
		music_fight = music_fights[0]
	var st := music_menu
	if st == null:
		return
	music = AudioStreamPlayer.new()
	music.stream = st
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	_apply_settings()
	music.play()


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume / 10.0, 0.0001)) if volume > 0 else -80.0)
	if music:
		music.volume_db = linear_to_db(music_vol / 10.0) - 8.0 if music_vol > 0 else -80.0
	if sfx:
		sfx.vol_db = linear_to_db(sfx_vol / 10.0) if sfx_vol > 0 else -80.0
	PlayerInput.mouse_sens = 0.0026 * sens / 5.0
	PlayerInput.stick_sens = 3.2 * (0.5 + sens / 10.0)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and not DisplayServer.get_name() == "headless":
		DisplayServer.window_set_mode(want)


# ================================================================ vues

func _set_views(n: int) -> void:
	for v in views:
		v.cont.queue_free()
	views.clear()
	for i in n:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.stretch_shrink = SHRINK
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view_root.add_child(c)
		var vp := SubViewport.new()
		vp.world_3d = get_viewport().find_world_3d()
		vp.audio_listener_enable_3d = false
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		c.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 72.0
		cam.near = 0.1
		cam.far = 160.0
		vp.add_child(cam)
		cam.current = true
		views.append({"cont": c, "vp": vp, "cam": cam, "follow": i, "yaw": 0.0, "pos": Vector3.ZERO, "shake": 0.0, "kick": 0.0, "snap": true, "hurt": 0.0, "speed": 0.0, "roll": 0.0, "punch": Vector3.ZERO})
	_layout_views()


func _layout_views() -> void:
	var size := ui.get_viewport_rect().size if ui else Vector2(480, 270)
	for i in views.size():
		var r := _view_rect(i, size)
		var c: SubViewportContainer = views[i].cont
		c.position = r.position
		c.size = r.size - Vector2(1.0 if r.end.x < size.x - 1.0 else 0.0, 1.0 if r.end.y < size.y - 1.0 else 0.0)


## Rectangle d'une vue : plein écran, côte à côte, ou grille 2 x 2.
func _view_rect(i: int, size: Vector2) -> Rect2:
	var n := views.size()
	if n <= 1:
		return Rect2(Vector2.ZERO, size)
	if n == 2:
		return Rect2(i * size.x / 2, 0, size.x / 2, size.y)
	return Rect2((i % 2) * size.x / 2, (i / 2) * size.y / 2, size.x / 2, size.y / 2)


func _update_cams(delta: float) -> void:
	for v in views:
		var cam: Camera3D = v.cam
		cam.cull_mask = (0xFFFFF & ~(0x1F << 10)) | (1 << (10 + clampi(int(v.follow), 0, 4)))
		v.shake = maxf(0.0, v.shake - delta * 2.5)
		v.kick = maxf(0.0, v.kick - delta * 5.0)
		var shake: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * v.shake * 0.5
		# coup de caméra dans le sens de l'impact, qui revient vite (ressort amorti)
		var pv: Vector3 = v.get("punch", Vector3.ZERO)
		shake += pv
		v.punch = pv.lerp(Vector3.ZERO, clampf(delta * 14.0, 0.0, 1.0))
		if mode in ["title", "options", "split", "controls", "defis", "online"]:
			var a := mode_t * 0.12
			# caméra basse qui lève les yeux vers les colonnes de la méga-structure
			cam.global_position = Vector3(cos(a) * 38.0, 4.0 + sin(a * 0.7) * 1.5, sin(a) * 38.0)
			cam.look_at(Vector3(-cos(a) * 30.0, 22.0, -sin(a) * 30.0))
			cam.fov = 78.0
			continue
		if mode == "select":
			_hangar_cam(cam, delta)
			continue
		if mode == "garage":
			_garage_cam(cam, delta)
			continue
		if hangar_bg:
			hangar_bg.visible = false
		if mechs.size() < 2:
			continue
		var m: Mech = mechs[v.follow]
		v.hurt = maxf(0.0, v.hurt - delta * 3.0)
		# Visée libre : la caméra suit l'orientation de visée du mecha
		var fwd := m.aim_flat()
		var adir := m.aim_dir()
		var anchor := m.global_position + Vector3.UP * (1.3 if m.legless() else 2.4)
		var desired := m.cam_origin()
		var q := PhysicsRayQueryParameters3D.create(anchor, desired, 1)
		var hit := m.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			desired = hit.position + (anchor - hit.position).normalized() * 0.5
		if v.snap:
			v.pos = desired
			v.snap = false
		# position un peu amortie (inertie), orientation directe (réactivité de la visée)
		v.pos = v.pos.lerp(desired, clampf(18.0 * delta, 0.0, 1.0))
		# Recul du tir : la caméra est projetée en arrière et le viseur saute.
		var kick: float = v.kick * v.kick
		# Effets de caméra : balancement des pas lourds, plongée à l'atterrissage,
		# roulis en virage et en dash.
		var hvel := Vector3(m.velocity.x, 0, m.velocity.z)
		var gait := clampf(hvel.length() / 8.0, 0.0, 1.0) if m.is_on_floor() and m.state == "move" else 0.0
		var bob := -absf(sin(m.walk_phase)) * 0.11 * gait * m.mass
		var dip: float = -m.squash * 0.7 - m.hit_jerk * 0.25
		var side_v := hvel.dot(fwd.cross(Vector3.UP).normalized())
		var want_roll := clampf(side_v * 0.006, -0.09, 0.09)
		if m.state in ["dash", "dashstrike", "ram"]:
			want_roll *= 2.2
		if m.state == "slide":
			want_roll += 0.05
		if m.wallrun:
			want_roll -= m.wallrun_side * 0.14
		v.roll = lerpf(float(v.get("roll", 0.0)), want_roll, clampf(6.0 * delta, 0.0, 1.0))
		cam.global_position = v.pos + shake - fwd * kick * 1.2 + Vector3.UP * (kick * 0.3 + bob + dip)
		cam.look_at(cam.global_position + adir * 20.0 + shake * 0.6 + Vector3.UP * (kick * 2.5 + dip * 0.6), Vector3.UP)
		cam.rotate_object_local(Vector3(0, 0, 1), float(v.roll) + sin(m.walk_phase) * 0.008 * gait * m.mass)
		# K.O. : la caméra tourne lentement autour de l'épave
		if mode == "ko" and (m.dead or (is_instance_valid(m.target) and m.target.dead)):
			var wreck: Mech = m if m.dead else m.target
			var oa: float = mode_t * 0.5 + v.follow * PI
			var op := wreck.global_position + Vector3(cos(oa) * 9.0, 4.5, sin(oa) * 9.0)
			cam.global_position = cam.global_position.lerp(op, clampf(mode_t * 1.5, 0.0, 1.0))
			cam.look_at(wreck.global_position + Vector3.UP * 1.5, Vector3.UP)
		# Champ de vision qui s'ouvre avec la vitesse réelle : on sent l'accélération
		var hv := Vector3(m.velocity.x, 0, m.velocity.z).length()
		var want_fov := 70.0 + clampf((hv - 8.0) * 0.55, 0.0, 16.0)
		if m.state in ["dash", "dashstrike", "ram"]:
			want_fov += 6.0
		v.speed = hv
		cam.fov = lerpf(cam.fov, want_fov, clampf(10.0 * delta, 0.0, 1.0)) + kick * 1.5
		# Exécution : caméra cinématique basse, de côté, sur les deux mechas
		for e: Mech in mechs:
			if e.state == "execute" and is_instance_valid(e.exec_target) and (e == m or e.exec_target == m):
				var t2: Mech = e.exec_target
				var mid := (e.global_position + t2.global_position) * 0.5
				var ax := t2.global_position - e.global_position
				ax.y = 0
				ax = ax.normalized()
				var sd := ax.cross(Vector3.UP).rotated(Vector3.UP, e.state_t * 0.35)
				cam.global_position = mid + sd * 6.5 + Vector3.UP * 1.6 - ax * 1.5 + shake
				cam.look_at(mid + Vector3.UP * 1.8, Vector3.UP)
				cam.fov = 58.0
				break


# ================================================================ services pour les mechas

func spawn_projectile(owner: Mech, kind: String, pos: Vector3, v: Vector3, dmg: float) -> void:
	var p := Projectile.new()
	world.add_child(p)
	p.setup(self, owner, kind, pos, v, dmg)


## Une pièce vient d'être arrachée : message pour la victime et l'attaquant.
func part_event(m: Mech, part: String) -> void:
	var i := mechs.find(m)
	if i < 0 or mode in ["title", "options", "split", "controls", "defis", "select", "online"]:
		return
	var mine := ""
	var theirs := ""
	match part:
		"legless":
			mine = "PLUS DE JAMBES !\nMODE TOURELLE : DEGATS +30%"
			theirs = "ENNEMI IMMOBILISE\n...MAIS TOUJOURS DANGEREUX"
		"overheat":
			events[i] = ["SURCHAUFFE !", 1.2]
			return
		"reattach":
			events[i] = ["BRAS REMONTE", 1.4]
			return
		"fall":
			events[i] = ["CHUTE DANS LE VIDE", 2.0]
			return
		"execute":
			events[i] = ["EXECUTION", 1.6]
			var ti := mechs.find(m.exec_target)
			if ti >= 0:
				events[ti] = ["EXECUTE", 1.6]
			return
		"pickup":
			events[i] = ["BRAS ENNEMI RAMASSE\nARME 2 : LE LANCER", 2.0]
			return
		"guard_break":
			events[i] = ["GARDE BRISEE !", 1.4]
			events[1 - i] = ["GARDE ENNEMIE BRISEE !", 1.4]
			return
		_:
			var info: Array = MechData.PARTS[part]
			mine = "%s DETRUIT\n%s" % [info[1], info[2]]
			theirs = "%s ENNEMI ARRACHE !" % info[1]
	events[i] = [mine, 2.5]
	# Arrachage : gros gel d'image et explosion sonore
	hitstop(0.22)
	sfx.play("boom", m.global_position, -2.0)
	for v in views:
		v.shake = maxf(v.shake, 1.0 if v.follow == i else 0.6)
	if theirs != "":
		events[1 - i] = [theirs, 2.0]


func parry_event(defender: Mech, attacker: Mech) -> void:
	var i := mechs.find(defender)
	if i < 0 or mode in ["title", "options", "split", "controls", "defis", "select", "online"]:
		return
	events[i] = ["PARADE PARFAITE !\nRIPOSTE : DEGATS +60%", 1.6]
	if attacker and attacker.state in ["melee", "slam"]:
		events[1 - i] = ["CONTRE !\nSYSTEMES SONNES", 1.4]
	for v in views:
		v.shake = maxf(v.shake, 0.5)


func kick(m: Mech, amount: float) -> void:
	var i := mechs.find(m)
	for v in views:
		if v.follow == i:
			v.kick = maxf(v.kick, clampf(amount, 0.0, 1.0) * 1.0 + 0.3)
			v.shake = maxf(v.shake, amount * 0.5)


## Coup de caméra orienté : l'image encaisse dans le sens du coup (visuel seulement).
func punch_at(pos: Vector3, dir: Vector3, amount: float) -> void:
	for v in views:
		if not v.has("punch"):
			continue
		var k := clampf(1.0 - mechs[v.follow].global_position.distance_to(pos) / 25.0, 0.0, 1.0) if v.follow < mechs.size() else 0.5
		v.punch = v.punch + dir.normalized() * amount * k


func shake_at(pos: Vector3, amount: float) -> void:
	for v in views:
		var k := 1.0
		if mechs.size() == 2 and mode not in ["title", "controls", "defis"]:
			k = clampf(1.0 - mechs[v.follow].global_position.distance_to(pos) / 30.0, 0.2, 1.0)
		v.shake = maxf(v.shake, amount * k)


## Gel d'image : compté en images de simulation (déterministe).
func hitstop(t: float) -> void:
	freeze = maxi(freeze, int(round(t * TICK_RATE)))


func frozen() -> bool:
	return freeze > 0 or net_stall


var hit_log := {}


func on_hit(m: Mech, dmg: float) -> void:
	if OS.is_debug_build() and m.target:
		var key: String = m.target.id + ":" + m.target.state
		hit_log[key] = hit_log.get(key, 0.0) + dmg
	var i := mechs.find(m)
	if i < 0:
		return
	# La victime sent le coup : tremblement et voile rouge
	for v in views:
		if v.follow == i:
			v.shake = maxf(v.shake, clampf(dmg / 60.0, 0.15, 0.9))
			v.hurt = maxf(v.hurt, clampf(dmg / 80.0, 0.25, 0.8))
	chain[i] = chain[i] + 1 if chain_t[i] > 0.0 else 1
	chain_t[i] = 1.1


func on_mech_died(m: Mech) -> void:
	sfx.play("ko")
	if range_mode and mode == "fight":
		# stand de tir : la cible détruite revient à sa place
		var ri := mechs.find(m)
		range_kills += 1 if ri > 0 else 0
		get_tree().create_timer(1.2).timeout.connect(func():
			if range_mode and is_instance_valid(m) and ri >= 0:
				m.reset_round(RANGE_POS[ri], Vector3(0, 0, -1) if ri > 0 else Vector3(0, 0, 1)))
		return
	if tuto and mode == "fight":
		# tutoriel : on remet le mecha détruit sur pied
		get_tree().create_timer(1.5).timeout.connect(func():
			if tuto and is_instance_valid(m):
				var i := mechs.find(m)
				if i == 1:
					_tuto_place(m)
				else:
					m.reset_round(TUTO_PLAYER_POS, (TUTO_TARGET_POS - TUTO_PLAYER_POS).normalized()))
		return
	if mode == "fight":
		stat(m, "deaths")
		if is_instance_valid(m.last_hit_by) and m.last_hit_by != m:
			stat(m.last_hit_by, "kills")
	if mode in ["title", "options", "split", "controls", "defis", "online"]:
		get_tree().create_timer(2.5).timeout.connect(_demo_reset)
		return
	if mode != "fight":
		return
	if kill_mode():
		var mi := mechs.find(m)
		var k: Mech = m.last_hit_by if is_instance_valid(m.last_hit_by) and m.last_hit_by != m else null
		if k:
			var ki := mechs.find(k)
			wins[ki] += 1
			if team_mode():
				wins[(ki + 2) % 4] += 1
			if wins[ki] >= wins_needed():
				_finish_match(ki, "%d DESTRUCTIONS" % wins_needed())
				return
			message = "%s DETRUIT" % _pname(mi)
			sub_message = "PAR %s" % _pname(ki)
		else:
			message = "%s DETRUIT" % _pname(mi)
			sub_message = ""
		msg_t = 1.5
		respawn[mi] = RESPAWN_TICKS
		return
	# la manche se termine quand il ne reste qu'un mecha (ou une équipe) debout
	var alive := []
	var alive_teams := {}
	for i in mechs.size():
		if not mechs[i].dead:
			alive.append(i)
			alive_teams[mechs[i].team] = true
	# la carcasse reste : couvert pour les survivants
	if alive.size() >= 2:
		arena.add_wreck(m.global_position, m.yaw, m.data.color)
	if alive.size() <= 1 or alive_teams.size() <= 1:
		_end_round(alive[0] if alive.size() >= 1 else -1, "K.O. !")
	else:
		message = "%s DETRUIT" % _pname(mechs.find(m))
		msg_t = 1.5


func _demo_reset() -> void:
	if mode in ["title", "options", "split", "controls", "defis", "online"]:
		_reset_positions()


# ================================================================ classement

var stats := [] # par mecha : kills, pièces arrachées, parades, exécutions, dégâts


func kill_mode() -> bool:
	return GOALS[goal_i][0] == "kills"


func wins_needed() -> int:
	return int(GOALS[goal_i][1])


func _goal_txt() -> String:
	return ("%d MANCHES" % wins_needed()) if not kill_mode() else ("%d KILLS" % wins_needed())


func _time_txt() -> String:
	return "ILLIMITE" if TIMES[time_i] == 0 else "%d MIN" % (TIMES[time_i] / 60)


## Mode kills : le mecha détruit revient à l'endroit le plus éloigné de ses ennemis.
func _respawn_tick() -> void:
	for i in mechs.size():
		if respawn[i] <= 0:
			continue
		respawn[i] -= 1
		if respawn[i] > 0:
			continue
		var m: Mech = mechs[i]
		var pool: Array = arena.spawns4 + arena.spawns
		var best: Vector3 = pool[0]
		var bd := -1.0
		for sp in pool:
			var near := 9999.0
			for o in mechs:
				if o != m and not o.dead and o.team != m.team:
					near = minf(near, o.global_position.distance_to(sp))
			if near > bd:
				bd = near
				best = sp
		m.reset_round(best, -Vector3(best.x, 0, best.z).normalized())
		m.invuln = 2.0
		fx.ring(best, 4.0, Color(0.4, 0.8, 1.0), 0.5)
		if i < views.size() or views.size() == 1:
			pass
		for v in views:
			if v.follow == i:
				v.snap = true


## Fin du temps : le meilleur score gagne (puis le plus de destructions).
func _time_up() -> void:
	var best := -1
	var tie := false
	for i in mechs.size():
		if best < 0:
			best = i
			continue
		var a: int = wins[i] * 1000 + int(stats[i].kills)
		var b: int = wins[best] * 1000 + int(stats[best].kills)
		if team_mode():
			a = (wins[i] + wins[(i + 2) % 4]) * 1000 + int(stats[i].kills + stats[(i + 2) % 4].kills)
			b = (wins[best] + wins[(best + 2) % 4]) * 1000 + int(stats[best].kills + stats[(best + 2) % 4].kills)
		if a > b:
			best = i
			tie = false
		elif a == b and (not team_mode() or i % 2 != best % 2):
			tie = true
	fighting = false
	_finish_match(-1 if tie else best, "TEMPS ECOULE")


func _finish_match(w: int, msg: String) -> void:
	fighting = false
	last_winner = w
	if w >= 0:
		for wi in mechs.size():
			if wi == w or (team_mode() and wi % 2 == w % 2):
				challenge(mechs[wi], "win")
	_set_mode("result")
	message = ("%s GAGNE !" % _pname(w)) if w >= 0 else "EGALITE"
	if team_mode() and w >= 0:
		message = "EQUIPE %s GAGNE !" % ["A", "B"][w % 2]
	sub_message = msg
	msg_t = 999.0
	sfx.play("fight")
	hitstop(0.35)


func _spawn5(i: int) -> Vector3:
	if i < 4:
		return arena.spawns4[i]
	var best: Vector3 = arena.spawns[0]
	var bd := -1.0
	for c: Vector3 in arena.spawns4 + arena.spawns + [Vector3(0, arena.spawns[0].y, 0)]:
		var dmin := 1e9
		for k in 4:
			dmin = minf(dmin, c.distance_to(arena.spawns4[k]))
		if dmin > bd and arena.floor_at(c) :
			bd = dmin
			best = c
	return best


func _reset_stats() -> void:
	stats = []
	for i in 5:
		stats.append({"kills": 0, "deaths": 0, "parts": 0, "parries": 0, "execs": 0, "dmg": 0.0})


func stat(m: Mech, key: String, v := 1.0) -> void:
	var i := mechs.find(m)
	if range_mode and i == 0 and key == "dmg":
		range_log.append([Time.get_ticks_msec(), v])
		range_total += v
		range_last = v
	if tuto and i == 0 and key == "dmg":
		if m.state == "heavy":
			tuto_c.heavy += 1
		elif m.state in Mech.MELEE_STATES:
			tuto_c.melee += 1
		else:
			tuto_c.shot += v
	if i < 0 or i >= stats.size() or mode not in ["fight", "ko"]:
		return
	stats[i][key] += v
	match key:
		"kills":
			challenge(m, "kill1")
			challenge(m, "kills")
			if m.state == "slide":
				challenge(m, "slide")
			elif m.wallrun:
				challenge(m, "wall")
			elif not m.is_on_floor():
				challenge(m, "air")
		"parts": challenge(m, "parts")
		"parries": challenge(m, "parry")
		"execs": challenge(m, "exec")
		"dmg": challenge(m, "dmg", v)


## Titres de fin de match : chaque record donne un titre à son détenteur.
func _titles() -> Array:
	var out := ["", "", "", ""]
	var cats := [["kills", "PREDATEUR"], ["parts", "BOUCHER"], ["parries", "MUR"], ["execs", "BOURREAU"], ["dmg", "ARTILLEUR"]]
	for c in cats:
		# le meilleur qui n'a pas encore de titre (à égalité : le premier)
		var best := -1
		var bv := 0.0
		for i in mechs.size():
			var v: float = stats[i][c[0]]
			if v > bv and out[i] == "":
				bv = v
				best = i
		if best >= 0:
			out[best] = c[1]
	for i in mechs.size():
		if out[i] == "":
			out[i] = "FANTOME" if stats[i]["deaths"] == 0 else "FERRAILLE"
	return out


func _draw_stats(size: Vector2) -> void:
	if stats.size() < mechs.size():
		return
	var y := size.y * 0.42 + 75.0
	var w := minf(size.x - 20.0, 420.0)
	var x := (size.x - w) * 0.5
	var cols := [["", 0.0], ["KILLS", 0.42], ["PIECES", 0.52], ["PARADES", 0.63], ["EXEC.", 0.75], ["DEGATS", 0.85]]
	ui.draw_rect(Rect2(x - 4, y - 9, w + 8, 12 + mechs.size() * 11), Color(0.02, 0.02, 0.03, 0.88))
	for c in cols:
		_txt(Vector2(x + w * float(c[1]), y), c[0], 6, Color(0.6, 0.6, 0.65))
	var tl := _titles()
	for i in mechs.size():
		var ry := y + 10.0 + i * 11.0
		var col: Color = P_COLORS[i % P_COLORS.size()]
		_txt(Vector2(x, ry), _pname(i), 7, col)
		_txt(Vector2(x + w * 0.27, ry), tl[i], 7, Color(1, 0.8, 0.3))
		var st: Dictionary = stats[i]
		var vals := [st.kills, st.parts, st.parries, st.execs, int(st.dmg)]
		for k in vals.size():
			_txt(Vector2(x + w * float(cols[k + 1][1]), ry), str(int(vals[k])), 7, Color(0.92, 0.92, 0.92))


func _end_round(w: int, msg: String) -> void:
	fighting = false
	last_winner = w
	if w >= 0 and w < mechs.size() and mechs[w].lost.is_empty():
		challenge(mechs[w], "clean") # manche gagnée sans perdre une pièce
	if w >= 0:
		wins[w] += 1
		if team_mode():
			wins[(w + 2) % 4] += 1 # le coéquipier marque aussi
	_set_mode("ko")
	ko_ticks = 0
	message = msg
	sub_message = ("%s REMPORTE LA MANCHE" % _pname(w)) if w >= 0 else "EGALITE"
	if team_mode() and w >= 0:
		sub_message = "EQUIPE %s REMPORTE LA MANCHE" % ["A", "B"][w % 2]
	msg_t = 99.0
	hitstop(0.35)


func _pname(i: int) -> String:
	if i < 0 or i >= mechs.size():
		return ""
	var who := "J%d" % (i + 1)
	if net_on:
		who = "VOUS :" if i == net_me else "ADVERSAIRE :"
	elif not versus and i >= 1:
		who = "IA" if mechs.size() <= 2 else "IA %d" % i
	if team_mode():
		who = "[%s] %s" % [["A", "B"][i % 2], who]
	return "%s %s" % [who, mechs[i].data.name]


# ================================================================ modes

func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0
	if m != "garage" and garage_node:
		garage_node.visible = false


func _clear_world() -> void:
	if arena:
		arena.clear_wrecks()
	for m in mechs:
		m.queue_free()
	mechs.clear()
	for p in get_tree().get_nodes_in_group("projectile"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("debris"):
		p.queue_free()
	fx.clear()
	freeze = 0


func _make_mechs(ids: Array, inputs: Array) -> void:
	_clear_world()
	for i in ids.size():
		var m := Mech.new()
		world.add_child(m)
		m.setup(self, ids[i][0], ids[i][1], i)
		m.set_meta("paint", str(paints[i]) if i < paints.size() else "")
		m.input = inputs[i]
		if team_mode():
			m.team = i % 2
		mechs.append(m)
	for i in ids.size():
		mechs[i].target = mechs[(i + 1) % ids.size()]
		if mechs[i].target.team == mechs[i].team:
			mechs[i].target = mechs[(i + 3) % ids.size()]
		if inputs[i] is AIInput:
			inputs[i].me = mechs[i]
	_reset_positions()


## Chacun pour soi : chaque mecha vise l'ennemi vivant le plus proche
## (sauf s'il a verrouillé une cible encore debout). Ordre fixe : déterministe.
func _assign_targets() -> void:
	if mechs.size() <= 2:
		return
	for m in mechs:
		if m.dead:
			continue
		if m.locked and is_instance_valid(m.target) and not m.target.dead:
			continue
		var best: Mech = null
		var bd := INF
		for o in mechs:
			if o == m or o.dead or o.team == m.team:
				continue
			var d := m.global_position.distance_squared_to(o.global_position)
			if d < bd - 0.01:
				bd = d
				best = o
		if best:
			m.target = best


func _reset_positions() -> void:
	if arena:
		arena.clear_wrecks()
	for p in get_tree().get_nodes_in_group("projectile"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("debris"):
		p.queue_free()
	for i in mechs.size():
		var sp: Vector3 = arena.spawns[i] if mechs.size() <= 2 else _spawn5(i)
		var fw := -Vector3(sp.x, 0, sp.z).normalized()
		mechs[i].reset_round(sp, fw)
	for i in mechs.size():
		mechs[i].target = mechs[(i + 1) % mechs.size()]
		if mechs[i].target.team == mechs[i].team:
			mechs[i].target = mechs[(i + 3) % mechs.size()]
	_assign_targets()
	for v in views:
		v.snap = true
	hp_show = [1.0, 1.0, 1.0, 1.0, 1.0]
	chain = [0, 0, 0, 0, 0]


## Revient à l'écran titre, dans le sous-menu `sub`, sur l'entrée `id`.
func _back_to(sub: String, id: String) -> void:
	_set_mode("title")
	title_sub = sub
	var l: Array = SUB_IDS[sub] if sub != "" else MAIN_IDS
	menu_i = maxi(0, l.find(id))
	sfx.play("menu")


## Quitte vers l'écran titre en rouvrant le sous-menu d'où l'on venait.
func _go_title_to(sub: String, id: String) -> void:
	_go_title()
	title_sub = sub
	menu_i = maxi(0, (SUB_IDS[sub] as Array).find(id))


## Sous-menu d'où vient la partie en cours.
func _origin_sub() -> Array:
	if tuto:
		return ["train", "tuto"]
	if range_mode:
		return ["train", "range"]
	if net_on:
		return ["play", "online"]
	return ["play", "versus" if versus else "solo"]


func _go_title() -> void:
	title_sub = ""
	tuto = false
	if range_mode:
		range_mode = false
		n_fighters = range_saved[0]
		arena_id = range_saved[1]
	get_tree().paused = false
	paused = false
	if net_on:
		net_on = false
		net.close()
	_set_mode("title")
	_demo_world()


## Combat IA contre IA en fond des menus.
# ================================================================ défis et stickers

## [compteur, nom, description, objectif] ; le défi n°k débloque le sticker n°FREE_STICKERS + k.
const CHALLENGES := [
	["kill1", "PREMIER SANG", "Detruire un mecha", 1],
	["kills", "CHASSEUR", "Detruire 25 mechas", 25],
	["parts", "BOUCHER", "Arracher 30 pieces", 30],
	["head", "TIREUR D'ELITE", "Toucher 40 fois une tete au tir", 40],
	["slide", "GLISSEUR", "Achever 3 mechas en glissade", 3],
	["wall", "FUNAMBULE", "Achever 3 mechas en course murale", 3],
	["air", "PILOTE", "Achever 5 mechas en plein vol", 5],
	["parry", "MUR", "Reussir 20 parades parfaites", 20],
	["exec", "BOURREAU", "Executer 5 mechas", 5],
	["clean", "INTACT", "Gagner 3 manches sans perdre de piece", 3],
	["win", "VETERAN", "Gagner 10 matchs", 10],
	["dmg", "DEMOLISSEUR", "Infliger 20 000 degats", 20000],
]
var prog := {} # progression des défis (sauvegardée)
var unlock_toast := [] # [texte, temps restant]


func sticker_unlocked(kind: int) -> bool:
	if kind < MechModel.FREE_STICKERS:
		return true
	var c: Array = CHALLENGES[kind - MechModel.FREE_STICKERS]
	return float(prog.get(c[0], 0.0)) >= float(c[3])


func _next_sticker(cur: int) -> int:
	var n := MechModel.EMBLEMS.size()
	var k := cur
	for i in n:
		k = (k + 1) % n
		if sticker_unlocked(k):
			return k
	return 0


## Un joueur humain d'ici fait avancer un défi (jamais l'IA ni le tutoriel).
func challenge(m: Mech, key: String, v := 1.0) -> void:
	if tuto or range_mode or not is_instance_valid(m) or mode not in ["fight", "ko"]:
		return
	var i := mechs.find(m)
	if i < 0 or (net_on and i != net_me) or (not net_on and not _is_human(i)):
		return
	var before := float(prog.get(key, 0.0))
	prog[key] = before + v
	for k in CHALLENGES.size():
		var c: Array = CHALLENGES[k]
		if c[0] == key and before < float(c[3]) and float(prog[key]) >= float(c[3]):
			unlock_toast.append(["STICKER DEBLOQUE : %s" % MechModel.EMBLEMS[MechModel.FREE_STICKERS + k], 3.5, c[1]])
			sfx.play("ok")
	_save_later = true


var _save_later := false


func _draw_unlock_toast(size: Vector2) -> void:
	if unlock_toast.is_empty():
		return
	var t: Array = unlock_toast[0]
	var a := clampf(float(t[1]) * 2.0, 0.0, 1.0)
	var r := Rect2(size.x * 0.5 - 110, size.y - 62, 220, 26)
	ui.draw_rect(r, Color(0.02, 0.02, 0.03, 0.9 * a))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(1, 0.8, 0.2, a))
	_txt(Vector2(r.position.x, r.position.y + 11), "DEFI REUSSI : " + str(t[2]), 7, Color(0.85, 0.85, 0.88, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_txt(Vector2(r.position.x, r.position.y + 22), str(t[0]), 9, Color(1, 0.8, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _tick_toasts(delta: float) -> void:
	if not unlock_toast.is_empty():
		unlock_toast[0][1] -= delta
		if unlock_toast[0][1] <= 0.0:
			unlock_toast.pop_front()
	if _save_later and mode not in ["fight", "intro"]:
		_save_later = false
		_save_settings()


func _draw_defis(size: Vector2) -> void:
	_txt(Vector2(0, 26), "DEFIS", 18, MENU_ORANGE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var done := 0
	for c in CHALLENGES:
		if float(prog.get(c[0], 0.0)) >= float(c[3]):
			done += 1
	_txt(Vector2(0, 36), "%d / %d STICKERS GAGNES  -  a coller sur le torse, l'epaule et la jambe dans le hangar" % [done, CHALLENGES.size()], 7, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var cols := 2
	var w := minf(size.x - 30.0, 440.0) / cols
	var x0 := (size.x - w * cols) * 0.5
	for k in CHALLENGES.size():
		var c: Array = CHALLENGES[k]
		var r := Rect2(x0 + (k % cols) * w + 2, 44 + (k / cols) * 27, w - 4, 24)
		var v := float(prog.get(c[0], 0.0))
		var goal := float(c[3])
		var ok := v >= goal
		ui.draw_rect(r, Color(0.02, 0.02, 0.03, 0.85))
		ui.draw_rect(Rect2(r.position, Vector2(2, r.size.y)), Color(1, 0.8, 0.2) if ok else Color(0.3, 0.3, 0.32))
		_txt(Vector2(r.position.x + 6, r.position.y + 9), str(c[1]), 8, Color(1, 0.8, 0.2) if ok else Color(0.92, 0.92, 0.92))
		_txt(Vector2(r.position.x + 6, r.position.y + 17), str(c[2]), 6, Color(0.7, 0.7, 0.74))
		var stk: String = MechModel.EMBLEMS[MechModel.FREE_STICKERS + k]
		_txt(Vector2(r.position.x, r.position.y + 9), ("STICKER " + stk) if ok else ("? " + stk), 6, Color(1, 0.8, 0.2) if ok else Color(0.5, 0.5, 0.52), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 5)
		var pw := r.size.x - 12
		ui.draw_rect(Rect2(r.position.x + 6, r.end.y - 5, pw, 2), Color(0.25, 0.25, 0.27))
		ui.draw_rect(Rect2(r.position.x + 6, r.end.y - 5, pw * clampf(v / goal, 0.0, 1.0), 2), Color(1, 0.8, 0.2) if ok else MENU_ORANGE)
		_txt(Vector2(r.position.x, r.position.y + 17), "%d / %d" % [mini(int(v), int(goal)), int(goal)], 6, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 5)
	_button(Rect2(size.x - 110, 8, 100, 14), "RETOUR", "act:back")


# ================================================================ stand de tir

## Sur le pont suspendu : le joueur au bout, trois cibles à 18, 35 et 60 m (la dernière bouge).
const RANGE_POS := [Vector3(0, 1, -40), Vector3(0, 1, -22), Vector3(-3, 1, -5), Vector3(0, 1, 20)]
var range_mode := false
var range_saved := [2, 0]
var range_log := [] # [ms, dégâts]
var range_total := 0.0
var range_last := 0.0
var range_kills := 0


func _start_range() -> void:
	range_saved = [n_fighters, arena_id]
	n_fighters = 4
	teams = false
	arena_id = 1
	ai_picks[1] = MechData.CLASSES.find("heavy")
	ai_picks[2] = MechData.CLASSES.find("titan")
	ai_picks[3] = MechData.CLASSES.find("striker")
	ai_pick[1] = ai_picks[1]
	_start_match()
	range_log = []
	range_total = 0.0
	range_last = 0.0
	range_kills = 0
	message = "STAND DE TIR"
	sub_message = "Cibles a 18, 35 et 60 m"
	for i in 4:
		var mm: Mech = mechs[i]
		mm.team = 0 if i == 0 else 1
		mm.reset_round(RANGE_POS[i], Vector3(0, 0, 1) if i == 0 else Vector3(0, 0, -1))
		if i > 0:
			var dm := TutoDummy.new()
			dm.game = self
			dm.me = mm
			dm.scheme = -1
			dm.strafe = i == 3
			mm.input = dm
	for v in views:
		v.snap = true


func _draw_range(size: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var recent := 0.0
	while not range_log.is_empty() and now - int(range_log[0][0]) > 5000:
		range_log.pop_front()
	for e in range_log:
		recent += float(e[1])
	var p: Mech = mechs[0]
	var dist := p.dist_to_target() if is_instance_valid(p.target) else 0.0
	var w := minf(size.x - 40.0, 300.0)
	var r := Rect2((size.x - w) * 0.5, 34, w, 26)
	ui.draw_rect(r, Color(0.02, 0.02, 0.03, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), MENU_ORANGE)
	var cells := [["DEGATS", "%d" % int(range_total)], ["DPS (5 s)", "%d" % int(recent / 5.0)], ["DERNIER COUP", "%d" % int(range_last)], ["CIBLE", "%d m" % int(dist)], ["DETRUITES", "%d" % range_kills]]
	var cw := w / cells.size()
	for k in cells.size():
		_txt(Vector2(r.position.x + k * cw, r.position.y + 11), cells[k][0], 6, Color(0.7, 0.7, 0.74), HORIZONTAL_ALIGNMENT_CENTER, cw)
		_txt(Vector2(r.position.x + k * cw, r.position.y + 22), cells[k][1], 10, MENU_ORANGE, HORIZONTAL_ALIGNMENT_CENTER, cw)
	_txt(Vector2(0, r.end.y + 9), "ECHAP : MENU", 6, Color(0.6, 0.6, 0.64), HORIZONTAL_ALIGNMENT_CENTER, size.x)


# ================================================================ tutoriel

var tuto := false
var tuto_step := 0
var tuto_t := 0.0
var tuto_done_t := -1.0
var tuto_c := {}
var tuto_base := {}


func _start_tuto() -> void:
	versus = false
	n_fighters = 2
	teams = false
	arena_id = 0
	ai_pick[1] = MechData.CLASSES.find("gunner")
	_start_match()
	tuto = true
	tuto_step = 0
	tuto_t = 0.0
	tuto_done_t = -1.0
	mechs[0].reset_round(TUTO_PLAYER_POS, (TUTO_TARGET_POS - TUTO_PLAYER_POS).normalized())
	_tuto_place(mechs[1])
	_tuto_snapshot()
	var dm := TutoDummy.new()
	dm.game = self
	dm.me = mechs[1]
	dm.scheme = -1
	mechs[1].input = dm


## La cible d'entraînement se tient à une vingtaine de mètres, à découvert.
const TUTO_TARGET_POS := Vector3(-15, 1, -15)
const TUTO_PLAYER_POS := Vector3(-30, 1, -24)


func _tuto_place(m: Mech) -> void:
	var to := mechs[0].global_position - TUTO_TARGET_POS
	to.y = 0
	m.reset_round(TUTO_TARGET_POS, to.normalized())


func _tuto_snapshot() -> void:
	tuto_c = {"melee": 0, "heavy": 0, "shot": 0.0, "jumped": false, "reloads": 0, "was_reloading": false, "fired": 0, "ammo": mechs[0].ammo, "dashes": 0, "was_dash": false, "slid": 0.0, "wall": 0.0, "spec": false}
	var p: Mech = mechs[0]
	tuto_base = {"pos": p.global_position, "parries": stats[0].parries, "parts": stats[0].parts}


## Touche (clavier) et bouton (manette 1) d'une action, pour les consignes.
func _bind_txt(i: int) -> String:
	var kb := _bind_key(i)
	var pb := _bind_pad(i)
	if pb == "":
		return kb
	return "%s  /  %s" % [kb, pb] if kb != "" else pb


func _bind_key(i: int) -> String:
	for k in PlayerInput.SCHEMES[0][i]:
		return PlayerInput.key_label(k)
	return ""


func _bind_pad(i: int) -> String:
	for c in PlayerInput.PAD_BINDS[0].get(i, []):
		return PlayerInput.pad_label(c)
	return ""


## Étapes du tutoriel : [id, titre, consigne, touche(s) à afficher].
## Les étapes dépendent de la classe (arme de mêlée ou arme à feu).
func _tuto_steps() -> Array:
	var melee := mechs.size() > 0 and Mech.MELEE_WEAPON.has(mechs[0].cls)
	var mv := "%s%s%s%s" % [_bind_key(0), _bind_key(2), _bind_key(1), _bind_key(3)]
	var out := [
		["move", "SE DEPLACER", "Avance de quelques metres. La souris (ou le stick droit) tourne la vue.", "%s  /  STICK GAUCHE" % mv],
		["jump", "SAUTER", "Saute, puis maintiens la touche pour planer aux propulseurs.", _bind_txt(4)],
		["dash", "DASH", "Fais 2 dashs. Ils esquivent et rapprochent vite.", _bind_txt(5)],
		["slide", "GLISSADE", "Glisse au sol en courant. En descente, tu accelères.", _bind_txt(6)],
		["wall", "COURSE MURALE", "Saute contre un mur en avançant : tu cours dessus (etape passee au bout de 20 s).", _bind_txt(4)],
	]
	if melee:
		out.append(["melee", "FRAPPER", "Chaque appui sur la gachette = un coup de lame. Frappe 3 fois.", _bind_txt(8)])
	else:
		out.append(["shoot", "TIRER", "Vise la cible et tire.", _bind_txt(8)])
		out.append(["reload", "RECHARGER", "Recharge, puis rappuie quand le curseur est dans la zone claire : +25% de degats.", _bind_txt(18)])
		out.append(["melee", "COUPS DE POING", "Au contact, frappe 3 fois. Sans lame, tes coups font moitie moins mal.", _bind_txt(7)])
	out.append(["heavy", "COUP LOURD", "Maintiens pour charger : le coup lourd brise la garde.", _bind_txt(16)])
	out.append(["parry", "PARADE", "La cible attaque : pare au moment du coup. La parade renvoie les degats ; parfaite, elle sonne.", _bind_txt(14)])
	out.append(["heat", "CHALEUR", "Dash, saut et parade chauffent le reacteur. Enchaine les dashs jusqu'a la SURCHAUFFE.", _bind_txt(5)])
	out.append(["special", "CAPACITE", "Declenche la capacite speciale de ton mecha.", _bind_txt(9)])
	out.append(["parts", "DEMEMBREMENT", "Arrache une piece a la cible. Sans jambes, un coup lourd de pres l'EXECUTE.", ""])
	return out


func _tuto_id() -> String:
	var st := _tuto_steps()
	return str(st[mini(tuto_step, st.size() - 1)][0])


func _tuto_check(p: Mech) -> bool:
	match _tuto_id():
		"move": return p.global_position.distance_to(tuto_base.pos) > 10.0
		"jump":
			if not p.is_on_floor() and p.velocity.y > 3.0:
				tuto_c.jumped = true
			return tuto_c.jumped and p.is_on_floor()
		"dash":
			var d: bool = p.state == "dash"
			if d and not tuto_c.was_dash:
				tuto_c.dashes += 1
			tuto_c.was_dash = d
			return tuto_c.dashes >= 2
		"slide":
			if p.state == "slide":
				tuto_c.slid += get_physics_process_delta_time()
			return tuto_c.slid > 0.5
		"wall":
			if p.wallrun:
				tuto_c.wall += get_physics_process_delta_time()
			return tuto_c.wall > 0.3 or tuto_t > 20.0
		"shoot":
			if p.ammo < int(tuto_c.ammo):
				tuto_c.fired += int(tuto_c.ammo) - p.ammo
			tuto_c.ammo = p.ammo
			return tuto_c.shot >= 40.0 or tuto_c.fired >= 6
		"reload":
			if p.reload_t > 0.0:
				tuto_c.was_reloading = true
			elif tuto_c.was_reloading:
				tuto_c.was_reloading = false
				tuto_c.reloads += 1
			return p.reload_fb > 0.5 or tuto_c.reloads >= 1
		"melee": return tuto_c.melee >= 3
		"heavy": return tuto_c.heavy >= 1
		"parry": return stats[0].parries > tuto_base.parries
		"heat": return p.overheat > 0.0
		"special": return p.special_cd > 2.5
		"parts": return stats[0].parts > tuto_base.parts or p.state == "execute"
	return false


func _tuto_tick(delta: float) -> void:
	if not tuto or mode != "fight" or mechs.size() < 2:
		return
	var p: Mech = mechs[0]
	var dm: Mech = mechs[1]
	# personne ne meurt pendant l'apprentissage (sauf la cible, remise sur pied)
	if p.hp < p.max_hp * 0.4:
		p.hp = p.max_hp
	if _tuto_id() != "parts" and dm.hp < dm.max_hp * 0.3:
		dm.hp = dm.max_hp
	if tuto_done_t >= 0.0:
		tuto_done_t += delta
		if tuto_done_t > 4.0:
			_go_title_to("train", "tuto")
		return
	tuto_t += delta
	if tuto_t > 0.6 and _tuto_check(p):
		tuto_step += 1
		tuto_t = 0.0
		sfx.play("ok")
		if tuto_step >= _tuto_steps().size():
			tuto_done_t = 0.0
		else:
			_tuto_snapshot()


func _draw_tuto(size: Vector2) -> void:
	var steps := _tuto_steps()
	var w := minf(size.x * 0.54, 300.0)
	var r := Rect2((size.x - w) * 0.5, 30, w, 50)
	ui.draw_rect(r, Color(0.01, 0.02, 0.05, 0.88))
	ui.draw_rect(r, Color(0.3, 0.55, 0.9, 0.6), false, 1.0)
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), MENU_ORANGE)
	if tuto_done_t >= 0.0:
		_txt(Vector2(r.position.x, r.position.y + 22), "FORMATION TERMINEE", 14, Color(0.5, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_txt(Vector2(r.position.x, r.position.y + 38), "Tu es pret pour le combat.", 8, Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var st: Array = steps[mini(tuto_step, steps.size() - 1)]
	# numéro d'étape dans une pastille, titre, consigne
	var badge := Rect2(r.position.x + 6, r.position.y + 7, 22, 16)
	ui.draw_rect(badge, MENU_ORANGE)
	_txt(Vector2(badge.position.x, badge.position.y + 12), "%d" % (tuto_step + 1), 10, Color(0.05, 0.04, 0.03), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x)
	_txt(Vector2(r.position.x + 34, r.position.y + 19), str(st[1]), 12, MENU_ORANGE)
	_txt(Vector2(r.end.x - 60, r.position.y + 17), "%d / %d" % [tuto_step + 1, steps.size()], 7, Color(0.6, 0.65, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 54)
	_txt(Vector2(r.position.x + 8, r.position.y + 33), str(st[2]), 7, Color(0.92, 0.93, 0.96), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16)
	if str(st[3]) != "":
		var kt := "TOUCHE : " + str(st[3])
		_txt(Vector2(r.position.x + 8, r.position.y + 44), kt, 7, Color(1, 0.8, 0.4), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16)
	# progression
	for k in steps.size():
		var seg := (w - 12) / steps.size()
		ui.draw_rect(Rect2(r.position.x + 6 + k * seg, r.end.y + 3, seg - 2, 3), MENU_ORANGE if k < tuto_step else (Color(1, 0.85, 0.5) if k == tuto_step else Color(0.25, 0.27, 0.32)))


## Reconstruit l'arène si une autre est choisie (décor et collisions).
func _set_arena(id: int) -> void:
	if arena and arena.layout == id:
		return
	if arena:
		world.remove_child(arena)
		arena.free()
	arena = Arena.new()
	arena.layout = id
	world.add_child(arena)


func _demo_world() -> void:
	_set_arena(10)
	sfx.db_offset = -14.0
	_set_views(1)
	var cl: Array = MechData.CLASSES.duplicate()
	cl.shuffle()
	var a := AIInput.new()
	var b := AIInput.new()
	a.level = 0.7
	b.level = 0.7
	_make_mechs([[MechData.frame_of(cl[0]), cl[0]], [MechData.frame_of(cl[1]), cl[1]]], [a, b])
	fighting = true
	message = ""


func _go_select() -> void:
	_set_mode("select")
	sfx.db_offset = 0.0
	if net_on:
		ready_p[net_me] = false # les autres ont peut-être déjà choisi
		net.in_match = false
		_send_pick()
	else:
		ready_p = [false, false, false, false, false]
		if not versus:
			for p in range(1, 4):
				ready_p[p] = true
	ai_pick = [randi() % MechData.FAMILIES.size(), randi() % MechData.CLASSES.size()]
	for p in 5:
		ai_picks[p] = randi() % MechData.CLASSES.size()
	ai_picks[1] = ai_pick[1]
	_set_views(1)
	_make_preview(true)


func _make_preview(full := false) -> void:
	var ids := _picked_ids()
	# Même nombre de mechas : on ne remplace que ceux dont la classe a changé,
	# les autres continuent de tourner sans bouger.
	if not full and mechs.size() == ids.size() and mode == "select":
		for i in ids.size():
			var old: Mech = mechs[i]
			# même classe et même peinture : on n'y touche pas
			if is_instance_valid(old) and old.cls == ids[i][1] and old.id == ids[i][0] and str(old.get_meta("paint", "")) == str(paints[i]):
				continue
			var keep_pos: Vector3 = old.global_position if is_instance_valid(old) else Vector3(-1.7 + i * 3.4, 2.6, 0)
			var keep_dir: Vector3 = old.look_dir if is_instance_valid(old) else Vector3(0, 0, 1)
			if is_instance_valid(old):
				old.queue_free()
			var m := Mech.new()
			world.add_child(m)
			m.setup(self, ids[i][0], ids[i][1], i)
			m.set_meta("paint", str(paints[i]))
			m.input = PlayerInput.new()
			if team_mode():
				m.team = i % 2
			m.global_position = keep_pos
			m.look_dir = keep_dir
			m.yaw = atan2(keep_dir.x, keep_dir.z)
			mechs[i] = m
		for i in mechs.size():
			mechs[i].target = mechs[(i + 1) % mechs.size()]
		fighting = false
		return
	var ins := []
	for i in ids.size():
		ins.append(PlayerInput.new())
	_make_mechs(ids, ins)
	fighting = false
	for i in mechs.size():
		mechs[i].global_position = Vector3(-1.7 + i * 3.4, 2.6, 0)
	for m in mechs:
		m.look_dir = Vector3(0, 0, 1)
		m.yaw = 0.0


func _picked_ids() -> Array:
	var out := []
	for p in fighters():
		var c: String = MechData.CLASSES[_pick_of(p)]
		out.append([MechData.frame_of(c), c])
	return out


## Peinture du mecha n° i : [[couleur 1, couleur 2] ou null, numéro, emblème]. Les IA gardent l'origine.
func paint_of(i: int, cls: String) -> Array:
	if i < 0 or i > 4 or (not _is_human(i) and mode in ["select", "intro", "fight", "ko", "result"]):
		return [null, "", 0]
	var pt: Array = paints[i]
	var num: String = "%02d" % int(pt[1]) if int(pt[1]) >= 0 else ""
	var cols = PAINTS[int(pt[0]) % PAINTS.size()][1]
	var c1i := int(pt[5]) if pt.size() > 7 else -1
	var c2i := int(pt[6]) if pt.size() > 7 else -1
	if c1i >= 0 or c2i >= 0:
		var base: Array = cols if cols is Array else [MechData.make(MechData.frame_of(cls), cls).color, MechData.make(MechData.frame_of(cls), cls).color2]
		cols = [SWATCH[c1i][1] if c1i >= 0 else base[0], SWATCH[c2i][1] if c2i >= 0 else base[1]]
	var glow = GLOWS[int(pt[7]) % GLOWS.size()][1] if pt.size() > 7 else null
	return [cols, num, [int(pt[2]), int(pt[3]), int(pt[4])], glow]


func _paint_from(v: Array) -> Array:
	var e := MechModel.EMBLEMS.size() - 1
	var out := [clampi(int(v[0]), 0, PAINTS.size() - 1), clampi(int(v[1]), -1, 99), clampi(int(v[2]), 0, e), 0, 0, -1, -1, 0]
	if v.size() >= 5:
		out[3] = clampi(int(v[3]), 0, e)
		out[4] = clampi(int(v[4]), 0, e)
	if v.size() >= 8:
		out[5] = clampi(int(v[5]), -1, SWATCH.size() - 1)
		out[6] = clampi(int(v[6]), -1, SWATCH.size() - 1)
		out[7] = clampi(int(v[7]), 0, GLOWS.size() - 1)
	return out


func _serial_txt(p: int, cn: String) -> String:
	if _is_human(p) and int(paints[p][1]) >= 0:
		return "%02d" % int(paints[p][1])
	return MechModel.SERIALS.get(cn, "00")


## Ligne de peinture sous la fenêtre du mecha : couleurs, numéro, emblème.
func _paint_row(p: int, fr: Rect2) -> void:
	var b := Rect2(fr.position.x + 2, fr.end.y - 13, fr.size.x - 4, 11)
	var over := _hit(b, "atl_open:%d" % p)
	ui.draw_rect(b, MENU_ORANGE if over or atelier_p == p else Color(0.02, 0.02, 0.03, 0.85))
	_txt(Vector2(b.position.x, b.position.y + 8.5), "ATELIER (Y) : COULEURS, NEONS, STICKERS", 6, Color(0.05, 0.04, 0.03) if over or atelier_p == p else Color(0.9, 0.9, 0.92), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


## 2 contre 2 : seulement à 4 mechas.
func team_mode() -> bool:
	return teams and fighters() == 4


## Nombre de mechas du match (en ligne : un par joueur connecté, 2 à 4).
func fighters() -> int:
	return clampi(net.n_players, 2, 5) if net_on else n_fighters


func _is_human(p: int) -> bool:
	if net_on:
		return true
	return p == 0 or versus


func _pick_of(p: int) -> int:
	if _is_human(p):
		return sel[p][1]
	return ai_pick[1] if p == 1 else ai_picks[p]


func _start_match(seed := -1) -> void:
	# musique de combat suivante
	if not music_fights.is_empty():
		fight_track = (fight_track + 1) % music_fights.size()
		music_fight = music_fights[fight_track]
	match_seed = seed if seed >= 0 else randi()
	rec = {}
	sfx.db_offset = 0.0
	events = [["", 0.0], ["", 0.0], ["", 0.0], ["", 0.0], ["", 0.0]]
	_set_arena(arena_id)
	var ids := _picked_ids()
	var pads := Input.get_connected_joypads()
	var in1 := PlayerInput.new()
	in1.scheme = 0
	in1.mouse = true
	var pmap := _pad_map()
	in1.pad = pmap[0]
	_apply_dev(in1, 0)
	# seul humain et pas de manette imposée : n'importe quelle manette convient
	in1.any_pad = not versus and not _dev_chosen()
	var in2: PlayerInput
	if versus:
		in2 = PlayerInput.new()
		in2.scheme = 1
		in2.pad = pmap[1]
		_apply_dev(in2, 1)
	else:
		in2 = AIInput.new()
		(in2 as AIInput).level = DIFF_LEVEL[difficulty]
	if net_on:
		# En ligne : les deux mechas lisent les commandes synchronisées
		var nins := []
		for k in fighters():
			var ni := NetInput.new()
			ni.game = self
			ni.index = k
			nins.append(ni)
		in1.pad = pads[0] if pads.size() > 0 else -1
		in1.any_pad = true
		net.begin_match(match_seed, net_delay, in1)
		net_tick = 0
		net_cur = 0
		ready_p = [false, false, false, false, false]
		_set_views(1)
		_make_mechs(ids, nins)
		views[0].follow = net_me
		wins = [0, 0, 0, 0, 0]
		_reset_stats()
		_reset_clock()
		round_n = 1
		_start_round()
		return
	var inputs := [in1, in2]
	var nf := ids.size()
	if nf > 2:
		# places 3 et 4 : manettes (en 2 joueurs+) ou IA (en solo)
		inputs = [in1]
		if versus:
			# les manettes vont d'abord aux derniers joueurs ; J1 garde clavier + souris,
			# J2 le clavier droit s'il n'a pas de manette
			var hum: Array = [in1]
			for p in range(1, nf):
				var ip := PlayerInput.new()
				ip.scheme = 1 if p == 1 else -1
				hum.append(ip)
			for p in nf:
				hum[p].pad = pmap[p]
				_apply_dev(hum[p], p)
			inputs = hum
		else:
			inputs.append(in2)
			for p in range(2, nf):
				var ai := AIInput.new()
				ai.level = DIFF_LEVEL[difficulty]
				inputs.append(ai)
	_set_views(nf if versus else 1)
	_make_mechs(ids, inputs)
	wins = [0, 0, 0, 0, 0]
	_reset_stats()
	_reset_clock()
	round_n = 1
	_start_round()


func _reset_clock() -> void:
	match_left = TIMES[time_i] * TICK_RATE
	respawn = [0, 0, 0, 0, 0]


func _start_round() -> void:
	rng.seed = hash([match_seed, round_n])
	tick = 0
	freeze = 0
	_reset_positions()
	fx.clear()
	timer = ROUND_TIME
	fighting = false
	_set_mode("intro")
	message = "MANCHE %d" % round_n if not kill_mode() else "PREMIER A %d DESTRUCTIONS" % wins_needed()
	sub_message = ""
	msg_t = 99.0
	sfx.play("ok")


## La simulation avance ici, à 60 images/s fixes : début de manche, chrono,
## fin de manche. Main passe avant les mechas dans l'arbre.
func _physics_process(_delta: float) -> void:
	if paused:
		return
	if net_on and mode in ["intro", "fight", "ko"]:
		# En ligne : on ne joue l'image que si les commandes des deux joueurs sont là
		net_stall = not net.ready_for(net_tick, 1.0 / TICK_RATE)
		if net_stall:
			stall_t += 1.0 / TICK_RATE
			if stall_t > 20.0:
				# plus aucune commande ne passe : on sort proprement
				stall_t = 0.0
				net._lost("LIAISON TROP INSTABLE : AUCUNE COMMANDE RECUE")
			return
		stall_t = 0.0
		net_cur = net_tick
		net_tick += 1
		if net_cur % 120 == 0:
			net.forget_before(net_cur)
			if mode == "fight":
				net.post_hash(net_cur, state_dump().hash())
	else:
		net_stall = false
	tick += 1
	_tuto_tick(1.0 / TICK_RATE)
	if range_mode and mode == "fight" and mechs.size() > 0 and mechs[0].hp < mechs[0].max_hp * 0.5:
		mechs[0].hp = mechs[0].max_hp
	if freeze > 0:
		freeze -= 1
		return
	_garage_tick()
	match mode:
		"intro":
			if tick >= INTRO_TICKS:
				message = "COMBAT !"
				msg_t = 0.8
				fighting = true
				sfx.play("fight")
				_set_mode("fight")
		"fight":
			_assign_targets()
			if kill_mode():
				_respawn_tick()
			# limite de temps du match (réglée dans le hangar)
			if match_left > 0 and not tuto and not range_mode:
				match_left -= 1
				if match_left == 0:
					match_left = -1
					_time_up()
		"ko":
			ko_ticks += 1
			if ko_ticks >= KO_TICKS:
				if last_winner >= 0 and wins[last_winner] >= wins_needed():
					_finish_match(last_winner, "ENTREE : REVANCHE    ECHAP : MENU")
				elif match_left < 0:
					_time_up()
				else:
					round_n += 1
					_start_round()


func record_input(idx: int, inp: PlayerInput) -> void:
	rec["%d:%d:%d" % [round_n, tick, idx]] = inp.to_frame()


func replay_frame(idx: int):
	return replay.get("%d:%d:%d" % [round_n, tick, idx])


## Empreinte de l'état de la simulation (test de déterminisme).
func state_dump() -> String:
	var a := [tick, round_n, timer, freeze, rng.state, wins, match_left, respawn]
	for m in mechs:
		a.append([m.global_position, m.velocity, m.hp, m.en, m.state, m.state_t, m.aim_yaw, m.aim_pitch, m.yaw, m.part_hp.values(), m.lost.keys(), m.ammo, m.stun_t, m.locked, m.lock_t, m.lock_cd])
	for p in get_tree().get_nodes_in_group("projectile"):
		if not p.is_queued_for_deletion():
			a.append([p.kind, p.global_position])
	for m in mechs:
		a.append([m.held_part, m.heat, m.overheat, m.wallrun, m.combo])
	for p in get_tree().get_nodes_in_group("pickup"):
		if not p.is_queued_for_deletion():
			a.append(["pk", p.part, p.global_position, p.landed, p.life])
	for d in get_tree().get_nodes_in_group("drone"):
		if not d.is_queued_for_deletion():
			a.append(["dr", d.global_position])
	return var_to_str(a)


## Le pointeur de la manette sert dans les menus et la pause, pas en combat.
func _pad_ptr_allowed() -> bool:
	return paused or mode not in ["intro", "fight", "ko"]


## Stick droit de n'importe quelle manette : déplace le pointeur des menus.
func _pad_pointer(delta: float) -> void:
	# retiré : dans les menus, la manette se pilote à la croix et au stick
	# gauche uniquement (le stick droit ne déplace plus de pointeur)
	pad_ptr_t = 0.0
	if true:
		return
	pad_ptr_t = maxf(0.0, pad_ptr_t - delta)
	if not _pad_ptr_allowed():
		pad_ptr_t = 0.0
		return
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var st := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if st.length() > v.length():
			v = st
	if v.length() < 0.2:
		return
	if pad_ptr_t <= 0.0 and (mouse_v.x < 0.0 or mouse_v.y < 0.0):
		mouse_v = ui_size * 0.5
	pad_ptr_t = 4.0
	v = v * (v.length() - 0.2) / (0.8 * v.length())
	mouse_v = (mouse_v + v * 260.0 * delta).clamp(Vector2.ZERO, ui_size)
	_mouse_hover()


func _process(delta: float) -> void:
	_pad_pointer(delta)
	_tick_toasts(delta)
	var rd := delta
	if paused:
		rd = 0.0
	quit_ask = maxf(0.0, quit_ask - delta)
	if net:
		net.scanning = mode == "online" and net.transport == ""
	mode_t += rd
	msg_t -= rd
	_vote_tick(rd)
	for i in 5:
		events[i][1] -= rd
		chain_t[i] -= delta
		if i < mechs.size():
			var r: float = mechs[i].hp / mechs[i].max_hp
			hp_show[i] = r if r > hp_show[i] else move_toward(hp_show[i], r, rd * 0.5)
	# Souris capturée pendant le combat, libre dans les menus et la pause
	var want_cap := mode in ["intro", "fight", "ko"] and not paused and quit_ask <= 0.0 and DisplayServer.window_is_focused()
	var mm := Input.MOUSE_MODE_CAPTURED if want_cap else (Input.MOUSE_MODE_HIDDEN if pad_used else Input.MOUSE_MODE_VISIBLE)
	if Input.mouse_mode != mm and DisplayServer.get_name() != "headless":
		Input.mouse_mode = mm
	_update_cams(rd if paused else delta)
	_update_music()
	ui.queue_redraw()


## Bascule entre la musique des menus et celle des combats.
func _update_music() -> void:
	# ambiance de fonderie pendant les combats, sous la musique
	if ambience == null and ResourceLoader.exists("res://audio/ambience.ogg"):
		var st: AudioStream = load("res://audio/ambience.ogg")
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		ambience = AudioStreamPlayer.new()
		ambience.stream = st
		add_child(ambience)
	if ambience:
		var on := mode in ["intro", "fight", "ko", "result"]
		ambience.volume_db = (linear_to_db(sfx_vol / 10.0) - 9.0) if sfx_vol > 0 else -80.0
		if on and not ambience.playing:
			ambience.play()
		elif not on and ambience.playing:
			ambience.stop()
	if music == null:
		return
	var want: AudioStream = music_fight if mode in ["intro", "fight", "ko", "result"] and music_fight else music_menu
	if want and music.stream != want:
		music.stream = want
		music.play()


# ================================================================ entrées des menus

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and bind_wait.size() == 2 and int(bind_wait[0]) >= 10:
		# réglage d'une manette : Échap annule, Retour arrière retire le bouton
		if e.physical_keycode in [KEY_BACKSPACE, KEY_DELETE]:
			PlayerInput.set_pad_bind(int(bind_wait[0]) - 10, int(bind_wait[1]), -1)
			_save_settings()
		if e.physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE, KEY_DELETE]:
			bind_wait = []
			sfx.play("menu")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and bind_wait.size() == 2:
		# Écran COMMANDES : la touche pressée devient celle de l'action choisie
		if e.physical_keycode == KEY_ESCAPE:
			pass
		elif e.physical_keycode in [KEY_BACKSPACE, KEY_DELETE]:
			PlayerInput.set_bind(bind_wait[0], bind_wait[1], 0)
		else:
			PlayerInput.set_bind(bind_wait[0], bind_wait[1], e.physical_keycode)
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed and bind_wait.size() == 2 and bind_wait[0] == 0 \
			and e.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		# bouton de souris choisi pour l'action (joueur 1 : clavier + souris)
		PlayerInput.set_bind(0, bind_wait[1], PlayerInput.MOUSE + e.button_index)
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and _ip_key(e):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		# Volume par le caractère tapé (- et +), quelle que soit la disposition du clavier
		var ch: String = char(e.unicode) if e.unicode > 0 else ""
		var numpad: bool = e.physical_keycode in [KEY_KP_ADD, KEY_KP_SUBTRACT]
		if ch in ["-", "+", "="] and not (numpad and mode in ["intro", "fight", "ko"]):
			_change_setting("volume", -1 if ch == "-" else 1)
			return
		_key(e.physical_keycode)
	elif e is InputEventJoypadButton and e.pressed:
		pad_used = true
		_pad_button(e.device, e.button_index)
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.4:
			pad_used = true
		_pad_axis(e.device, e.axis, e.axis_value)
	elif e is InputEventMouseMotion:
		# la souris bouge vraiment (pas un tremblement) : son curseur revient
		if pad_used and e.relative.length() > 3.0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			pad_used = false
			pad_ptr_t = 0.0
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if net_on and net.local_input:
				# en ligne : la souris pilote nos commandes locales (envoyées au réseau)
				net.local_input.add_mouse(e.relative)
			else:
				for m in mechs:
					if m.input:
						m.input.add_mouse(e.relative)
		else:
			mouse_v = e.position / k
			_mouse_hover()
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		pad_used = false
		mouse_v = e.position / k
		if e.button_index == MOUSE_BUTTON_LEFT:
			_mouse_click()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_action("back_pad", 0)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and friends_open:
			friends_scroll += -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
			var a := _hit_at()
			var mi := -1
			for pre in ["menu:", "menuL:", "menuR:"]:
				if a.begins_with(pre):
					mi = int(a.substr(pre.length()))
			var wid := ""
			if a.begins_with("menu:") and mi < _vis_menu().size():
				wid = _vis_menu()[mi]
			elif mi >= 0:
				wid = MENU[mi]
			if wid in ["diff", "volume", "music", "sfx", "sens"]:
				# molette sur un réglage : monter / baisser
				_change_setting(wid, 1 if up else -1)
			elif mode == "select":
				_action("up" if up else "down", 0)


## Zones cliquables enregistrées pendant le dessin (coordonnées virtuelles).
func _hit(r: Rect2, action: String) -> bool:
	hits.append([r, action])
	return r.has_point(mouse_v)


func _hit_at() -> String:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(mouse_v):
			return hits[i][1]
	return ""


func _mouse_hover() -> void:
	var a := _hit_at()
	if paused and pause_page == "options" and a.begins_with("menu:"):
		menu_i = int(a.substr(5))
		if OPT_IDS[menu_i] == "back":
			pause_page = ""
			sfx.play("menu")
		return
	if paused and pause_page == "controls" and a == "act:back":
		bind_wait = []
		pause_page = ""
		sfx.play("menu")
		return
	if mode in ["title", "options", "split"] and a.begins_with("menu:"):
		var i := int(a.substr(5))
		if i != menu_i:
			menu_i = i
			sfx.play("menu")


func _mouse_click() -> void:
	var a := _hit_at()
	if a == "":
		if mode == "controls":
			_action("back", 0)
		return
	if a.begins_with("lan:"):
		lan_pick = a.substr(4)
		_online_action("join_lan")
		return
	if a.begins_with("ctrltab:"):
		ctrl_tab = int(a.substr(8))
		bind_wait = []
		sfx.play("menu")
		return
	if a.begins_with("padbtn:"):
		# clic sur un bouton de la manette dessinée : on change la touche de son action
		var code := int(a.substr(7))
		for i in PlayerInput.PAD_ACTIONS:
			if code in PlayerInput.PAD_BINDS[pad_tab].get(i, []):
				bind_wait = [10 + pad_tab, i]
				sfx.play("menu")
				return
		return
	if a.begins_with("padtab:"):
		pad_tab = int(a.substr(7))
		bind_wait = []
		sfx.play("menu")
		return
	if a.begins_with("bind:"):
		var parts := a.substr(5).split(":")
		bind_wait = [int(parts[0]), int(parts[1])]
		sfx.play("menu")
		return
	if a == "binds_reset":
		PlayerInput.reset_binds()
		bind_wait = []
		_save_settings()
		sfx.play("ok")
		return
	if a.begins_with("menu:"):
		menu_i = int(a.substr(5))
		_action("right" if _vis_menu()[menu_i] in ["diff", "volume", "music", "sfx", "sens"] else "ok", 0)
	elif a.begins_with("menuL:") or a.begins_with("menuR:"):
		# boutons - et + des réglages (menu principal et pause)
		var mi := int(a.substr(6))
		if mode == "options":
			menu_i = OPT_IDS.find(MENU[mi])
		_change_setting(MENU[mi], -1 if a.begins_with("menuL:") else 1)
	elif a.begins_with("act:"):
		_action(a.substr(4), 0)
	elif a.begins_with("dev:"):
		_cycle_dev(int(a.substr(4)))
	elif a.begins_with("aipick:"):
		var ap := a.split(":")
		var slot := int(ap[1])
		ai_picks[slot] = int(ap[2])
		if slot == 1:
			ai_pick[1] = int(ap[2])
		sfx.play("menu")
		_make_preview()
	elif a == "diff":
		_change_setting("diff", 1)
	elif a.begins_with("finv:"):
		var fid := int(a.substr(5))
		net.steam_invite_friend(fid)
		friends_sent[fid] = true
		sfx.play("ok")
	elif a.begins_with("atl_open:"):
		var ap := int(a.substr(9))
		if ap >= 0 and ap < 5 and not ready_p[ap]:
			atelier_p = ap
			atelier_i = 0
			sfx.play("ok")
	elif a.begins_with("atl:"):
		var ab := a.split(":")
		atelier_i = int(ab[1])
		_atelier_change(int(ab[2]))
	elif a.begins_with("paint:"):
		var pp := a.split(":")
		var who := int(pp[1])
		var k := int(pp[2])
		if who >= 0 and who < 5 and not ready_p[who]:
			var pt: Array = paints[who]
			match k:
				0: pt[0] = (int(pt[0]) + 1) % PAINTS.size()
				1:
					var cur := int(pt[1]) if int(pt[1]) >= 0 else int(MechModel.SERIALS.get(MechData.CLASSES[sel[who][1]], "0"))
					pt[1] = (cur + 1) % 100
				2, 3, 4: pt[k] = _next_sticker(int(pt[k]))
			sfx.play("menu")
			_save_settings()
			_make_preview()
			if net_on:
				_send_pick()
	elif a.begins_with("gar:"):
		_garage_pick(int(a.substr(4)))
	elif a.begins_with("vote:") and mode == "vote" and vote_done_t < 0.0:
		var vw2 := net_me if net_on else 0
		vote_cur[vw2] = int(a.substr(5))
		_cast_vote(vw2, int(vote_cur[vw2]))
	elif a.begins_with("pick:"):
		var pp := a.split(":")
		var who := int(pp[1])
		if not ready_p[who]:
			sel[who][1] = int(pp[2])
			sfx.play("menu")
			_make_preview()
			if net_on:
				_send_pick()
	elif a == "resume":
		_unpause()
	elif a.begins_with("pause:"):
		var pv := _pause_ids()
		var pi := int(a.substr(6))
		if pi < pv.size():
			pause_i = pi
			_pause_do(pv[pi])
	elif a == "to_title":
		_go_title()


func _key(kc: int) -> void:
	var p := -1
	var a := ""
	match kc:
		KEY_W: a = "up"; p = 0
		KEY_S: a = "down"; p = 0
		KEY_A: a = "left"; p = 0
		KEY_D: a = "right"; p = 0
		KEY_SPACE, KEY_F, KEY_G: a = "ok"; p = 0
		KEY_UP, KEY_I, KEY_KP_8: a = "up"; p = 1
		KEY_DOWN, KEY_K, KEY_KP_5: a = "down"; p = 1
		KEY_LEFT, KEY_J, KEY_KP_4: a = "left"; p = 1
		KEY_RIGHT, KEY_L, KEY_KP_6: a = "right"; p = 1
		KEY_ENTER, KEY_KP_ENTER, KEY_KP_0, KEY_N: a = "ok"; p = 1
		KEY_ESCAPE: a = "back"
		KEY_BACKSPACE: a = "quit"
		KEY_F11:
			fullscreen = not fullscreen
			_apply_settings()
			_save_settings()
		KEY_PAGEDOWN:
			_change_setting("volume", -1)
		KEY_PAGEUP:
			_change_setting("volume", 1)
	if a != "":
		_action(a, p)


func _change_setting(id: String, d: int) -> void:
	match id:
		"diff": difficulty = (difficulty + 3 + d) % 3
		"volume": volume = clampi(volume + d, 0, 10)
		"music": music_vol = clampi(music_vol + d, 0, 10)
		"sfx": sfx_vol = clampi(sfx_vol + d, 0, 10)
		"sens": sens = clampi(sens + d, 1, 10)
		"pixels":
			SHRINK = clampi(SHRINK + d, 1, 3)
			for v in views:
				v.cont.stretch_shrink = SHRINK
		"full": fullscreen = not fullscreen
	_apply_settings()
	_save_settings()
	sfx.play("menu")


## Manette de chaque joueur humain (-1 = clavier). Règle unique pour le hangar
## et le combat : assez de manettes → J1 a la 1re, J2 la 2e… ; sinon elles vont
## aux derniers joueurs (J1 garde clavier + souris, J2 le clavier droit).
func _pad_map() -> Array:
	var pads := Input.get_connected_joypads()
	var nh := fighters() if versus else 1
	var out := []
	for p in nh:
		out.append(-1)
	if _dev_chosen():
		for p in nh:
			var d: int = dev_sel[p]
			if d >= 2 and d - 2 < pads.size():
				out[p] = pads[d - 2]
		return out
	if pads.size() >= nh:
		for p in nh:
			out[p] = pads[p]
	else:
		for i in pads.size():
			out[nh - pads.size() + i] = pads[i]
	return out


func _dev_chosen() -> bool:
	for d in dev_sel:
		if d != -1:
			return true
	return false


## Commande effective du joueur p : 0 clavier + souris, 1 clavier droit,
## 2 + k manette k + 1, -1 rien.
func _eff_dev(p: int) -> int:
	var pads := Input.get_connected_joypads()
	if _dev_chosen():
		var d: int = dev_sel[p]
		return d if d < 2 or d - 2 < pads.size() else -1
	var pm := _pad_map()
	var dev: int = pm[p] if p < pm.size() else -1
	if dev >= 0:
		return 2 + pads.find(dev)
	return 0 if p == 0 else (1 if p == 1 else -1)


func _dev_name(d: int) -> String:
	match d:
		0: return "CLAVIER + SOURIS"
		1: return "CLAVIER DROIT"
		-1: return "AUCUNE"
	return "MANETTE %d" % (d - 1)


## Clic sur la commande du joueur p : option suivante ; un autre joueur qui
## l'avait prend l'ancienne commande de p (échange).
func _cycle_dev(p: int) -> void:
	var nh := fighters() if versus else 1
	var cur := []
	for q in 5:
		cur.append(_eff_dev(q) if q < nh else -1)
	var opts := [0, 1]
	for k in Input.get_connected_joypads().size():
		opts.append(2 + k)
	var old: int = cur[p]
	var nxt: int = opts[(opts.find(old) + 1) % opts.size()]
	for q in nh:
		if q != p and cur[q] == nxt:
			cur[q] = old
	cur[p] = nxt
	dev_sel = cur
	sfx.play("menu")


## Applique au joueur p la commande choisie dans le hangar.
func _apply_dev(ip: PlayerInput, p: int) -> void:
	if not _dev_chosen():
		return
	var pads := Input.get_connected_joypads()
	var d: int = dev_sel[p]
	ip.scheme = 0 if d == 0 else (1 if d == 1 else -1)
	ip.mouse = d == 0
	ip.pad = pads[d - 2] if d >= 2 and d - 2 < pads.size() else -1


func _pad_player(device: int) -> int:
	var m := _pad_map()
	var p := m.find(device)
	return p if p >= 0 else 0


## Écran COMMANDES : attente d'un bouton pour la manette « slot » (bind_wait = [10 + slot, action]).
func _pad_capture(device: int, code: int) -> bool:
	if bind_wait.size() != 2 or int(bind_wait[0]) < 10:
		return false
	var slot := int(bind_wait[0]) - 10
	var list := Input.get_connected_joypads()
	if slot < list.size() and list[slot] != device:
		return true # une autre manette : on attend celle qu'on règle
	PlayerInput.set_pad_bind(slot, int(bind_wait[1]), code)
	bind_wait = []
	_save_settings()
	sfx.play("ok")
	return true


## Écrans où la croix déplace un cadre de sélection de bouton en bouton
## (les listes simples du titre, des options et de la pause gardent leur
## navigation propre ; le hangar à plusieurs joueurs aussi, chacun sa manette).
func _focus_mode() -> bool:
	if not _pad_ptr_allowed() or not bind_wait.is_empty():
		return false
	if friends_open:
		return true
	if paused:
		return pause_page == "controls"
	if mode in ["title", "options", "split", "vote", "garage"]:
		return false
	if mode == "select":
		return not versus and atelier_p < 0
	return true


## Bouton sous le cadre de sélection (le plus haut sous le point), -1 sinon.
func _focus_idx() -> int:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(mouse_v):
			return i
	return -1


## Déplace le cadre vers le bouton le plus proche dans la direction donnée.
func _focus_move(d: Vector2) -> void:
	pad_used = true
	pad_ptr_t = 0.0
	if hits.is_empty():
		return
	var cur := _focus_idx()
	if cur < 0:
		_focus_snap()
		return
	var cr: Rect2 = hits[cur][0]
	var c := cr.get_center()
	var best := -1
	var best_s := INF
	var side := Vector2(-d.y, d.x)
	for i in hits.size():
		var r: Rect2 = hits[i][0]
		if i == cur or r.has_point(c) or cr.encloses(r):
			continue
		var dl := r.get_center() - c
		var along := dl.dot(d)
		if along <= 1.0:
			continue
		var s := along + absf(dl.dot(side)) * 2.5
		if s < best_s:
			best_s = s
			best = i
	if best >= 0 and friends_open and d.y != 0.0 and str(hits[best][1]) == "act:friends_close" and str(hits[cur][1]).begins_with("finv:") and _friends_more(1):
		best = -1 # en bas de la liste : on fait défiler avant d'aller sur FERMER
	if best < 0 and friends_open and d.y != 0.0 and str(hits[cur][1]).begins_with("finv:"):
		if _friends_more(int(signf(d.y))):
			friends_scroll += int(signf(d.y))
			sfx.play("menu")
		return
	if best >= 0:
		mouse_v = hits[best][0].get_center()
		sfx.play("menu")
		_mouse_hover()
		# au hangar : passer sur une classe la choisit tout de suite (aperçu)
		if str(hits[best][1]).begins_with("pick:"):
			_mouse_click()


## Place le cadre sur le bouton le plus proche du point actuel.
func _focus_snap() -> void:
	# au hangar : on part de la classe choisie par ce joueur
	if mode == "select" and not friends_open:
		var me := net_me if net_on else 0
		var want := "pick:%d:%d" % [me, _pick_of(me)]
		for h in hits:
			if h[1] == want:
				mouse_v = h[0].get_center()
				_mouse_hover()
				return
	var best := -1
	var best_d := INF
	var p := mouse_v if mouse_v.x >= 0.0 and mouse_v.y >= 0.0 else ui_size * Vector2(0.5, 0.3)
	for i in hits.size():
		var dd: float = hits[i][0].get_center().distance_squared_to(p)
		if dd < best_d:
			best_d = dd
			best = i
	if best >= 0:
		mouse_v = hits[best][0].get_center()
		_mouse_hover()


func _pad_button(device: int, b: int) -> void:
	if _pad_capture(device, b):
		return
	if _focus_mode():
		var dirs := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}
		if dirs.has(b):
			_focus_move(dirs[b])
			return
		if b == JOY_BUTTON_A and _focus_idx() >= 0:
			pad_ptr_t = 0.0
			# A sur la classe choisie au hangar : prêt
			if mode == "select" and str(hits[_focus_idx()][1]).begins_with("pick:"):
				_action("ok", _pad_player(device))
				return
			_mouse_click()
			return
	# pointeur actif sur un bouton : A clique dessus
	if b == JOY_BUTTON_A and pad_ptr_t > 0.0 and _pad_ptr_allowed() and _hit_at() != "":
		pad_ptr_t = 4.0
		_mouse_click()
		return
	var p := _pad_player(device)
	# Y au hangar : ouvre / ferme l'atelier de peinture de ce joueur
	if b == JOY_BUTTON_Y and mode == "select":
		var who := net_me if net_on else (p if versus else 0)
		if atelier_p == who:
			atelier_p = -1
			sfx.play("menu")
		elif atelier_p < 0 and not ready_p[who]:
			atelier_p = who
			atelier_i = 0
			sfx.play("ok")
		return
	match b:
		JOY_BUTTON_DPAD_UP: _action("up", p)
		JOY_BUTTON_DPAD_DOWN: _action("down", p)
		JOY_BUTTON_DPAD_LEFT: _action("left", p)
		JOY_BUTTON_DPAD_RIGHT: _action("right", p)
		JOY_BUTTON_A: _action("ok", p)
		JOY_BUTTON_B: _action("back_pad", p)
		JOY_BUTTON_START: _action("back" if mode in ["fight", "intro"] else "ok", p)
		JOY_BUTTON_BACK: _action("quit", p)


func _pad_axis(device: int, axis: int, v: float) -> void:
	if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and v > 0.6:
		_pad_capture(device, PlayerInput.PAD_AXIS + axis)
		return
	if axis != JOY_AXIS_LEFT_X and axis != JOY_AXIS_LEFT_Y:
		return
	var key := "%d_%d" % [device, axis]
	var dir := 0 if absf(v) < 0.6 else int(signf(v))
	if _axis_latch.get(key, 0) == dir:
		return
	_axis_latch[key] = dir
	if dir == 0:
		return
	if _focus_mode():
		_focus_move(Vector2(dir, 0) if axis == JOY_AXIS_LEFT_X else Vector2(0, dir))
		return
	var p := _pad_player(device)
	if axis == JOY_AXIS_LEFT_X:
		_action("right" if dir > 0 else "left", p)
	else:
		_action("down" if dir > 0 else "up", p)


func _action(a: String, p: int) -> void:
	if mode in ["fight", "intro", "ko"] and net_on:
		# En ligne, pas de pause : ECHAP deux fois pour abandonner
		if a in ["back", "quit"]:
			if quit_ask > 0.0:
				_go_online()
				net_msg = "PARTIE ABANDONNEE"
			else:
				quit_ask = 2.0
		return
	if mode in ["fight", "intro", "ko"]:
		if paused and pause_page == "options":
			menu_i = clampi(menu_i, 0, OPT_IDS.size() - 1)
			var oid: String = OPT_IDS[menu_i]
			if a in ["back", "back_pad", "quit"] or (a == "ok" and oid == "back"):
				pause_page = ""
				sfx.play("menu")
			elif a == "up":
				menu_i = (menu_i + OPT_IDS.size() - 1) % OPT_IDS.size()
				sfx.play("menu")
			elif a == "down":
				menu_i = (menu_i + 1) % OPT_IDS.size()
				sfx.play("menu")
			elif oid in SETTING_IDS and a in ["left", "right", "ok"]:
				_change_setting(oid, -1 if a == "left" else 1)
			return
		if paused and pause_page == "controls":
			if bind_wait.is_empty() and a in ["left", "right"]:
				ctrl_tab = (ctrl_tab + (1 if a == "right" else 5)) % 6
				sfx.play("menu")
			elif a in ["back", "back_pad", "quit"]:
				bind_wait = []
				pause_page = ""
				sfx.play("menu")
			return
		if paused:
			var pv := _pause_ids()
			pause_i = clampi(pause_i, 0, pv.size() - 1)
			if a == "up":
				pause_i = (pause_i + pv.size() - 1) % pv.size()
				sfx.play("menu")
			elif a == "down":
				pause_i = (pause_i + 1) % pv.size()
				sfx.play("menu")
			elif a == "ok":
				_pause_do(pv[pause_i])
			elif a in ["back", "back_pad"]:
				_unpause()
				sfx.play("menu")
			elif a == "quit":
				_go_title()
			return
		if a == "back" and mode != "ko":
			paused = true
			pause_page = ""
			pause_i = 0
			get_tree().paused = true
			sfx.play("menu")
		return
	match mode:
		"title", "options", "split":
			var vis := _vis_menu()
			menu_i = clampi(menu_i, 0, vis.size() - 1)
			var id: String = vis[menu_i]
			if a == "up":
				menu_i = (menu_i + vis.size() - 1) % vis.size()
				sfx.play("menu")
			elif a == "down":
				menu_i = (menu_i + 1) % vis.size()
				sfx.play("menu")
			elif id in SETTING_IDS and a in ["left", "right", "ok"]:
				_change_setting(id, -1 if a == "left" else 1)
			elif mode == "split" and (a in ["back", "back_pad", "quit"] or (a == "ok" and id == "back")):
				_back_to("play", "versus")
			elif mode == "split" and a == "ok":
				sfx.play("ok")
				versus = true
				n_fighters = int(id.substr(1))
				_go_select()
			elif mode == "options" and (a in ["back", "back_pad", "quit"] or (a == "ok" and id == "back")):
				_back_to("system", "options")
			elif mode == "title" and title_sub != "" and (a in ["back", "back_pad", "quit"] or (a == "ok" and id == "back")):
				_back_to("", title_sub)
			elif mode == "title" and title_sub == "" and a in ["back", "back_pad"]:
				menu_i = MAIN_IDS.find("quit")
				sfx.play("menu")
			elif a == "ok" and id in SUB_IDS:
				sfx.play("ok")
				title_sub = id
				menu_i = 0
				mode_t = 0.0
			elif a == "ok":
				sfx.play("ok")
				match id:
					"solo":
						range_mode = false
						versus = false
						n_fighters = 2
						_go_select()
					"range":
						range_mode = true
						versus = false
						n_fighters = 2
						_go_select()
					"tuto":
						_start_tuto()
					"defis":
						_set_mode("defis")
					"garage":
						_go_garage()
					"versus":
						_set_mode("split")
						menu_i = 0
					"online":
						_go_online()
					"controls":
						_set_mode("controls")
					"options":
						_set_mode("options")
						menu_i = 0
					"quit":
						get_tree().quit()
		"vote":
			var vw := p
			if not versus or vw < 0:
				vw = 0 if not versus else maxi(p, 0)
			if net_on:
				vw = net_me
			if vote_done_t >= 0.0:
				return
			var na := Arena.NAMES.size()
			if a in ["left", "right", "up", "down"]:
				var step: int = {"left": -1, "right": 1, "up": -5, "down": 5}[a]
				vote_cur[vw] = (int(vote_cur[vw]) + int(step) + na * 2) % na
				sfx.play("menu")
			elif a == "ok":
				_cast_vote(vw, int(vote_cur[vw]))
			elif a in ["back", "back_pad", "quit"]:
				if int(votes[vw]) >= 0:
					_cast_vote(vw, -1)
				elif not net_on:
					_go_select()
		"garage":
			if a in ["left", "up"]:
				_garage_pick(garage_i - 1)
			elif a in ["right", "down"]:
				_garage_pick(garage_i + 1)
			elif a in ["back", "back_pad", "quit"]:
				_leave_garage()
			elif a in ["gar_demo", "ok"] and garage_demo:
				garage_demo.active = not garage_demo.active
				garage_demo.t = 0.0
				sfx.play("ok")
		"defis":
			if a in ["ok", "back", "back_pad", "quit"]:
				_back_to("train", "defis")
		"controls":
			if bind_wait.is_empty() and a in ["left", "right"]:
				ctrl_tab = (ctrl_tab + (1 if a == "right" else 5)) % 6
				sfx.play("menu")
			elif a in ["ok", "back", "back_pad", "quit"]:
				bind_wait = []
				_back_to("system", "controls")
				sfx.play("menu")
		"online":
			_online_action(a)
		"select":
			var who := p
			if not versus or who < 0:
				who = 0 if not versus else maxi(p, 0)
			if net_on:
				who = net_me
			if atelier_p >= 0:
				if atelier_p != who and versus and not net_on:
					return
				if a == "up":
					atelier_i = (atelier_i + ATELIER_ROWS.size() - 1) % ATELIER_ROWS.size()
					sfx.play("menu")
				elif a == "down":
					atelier_i = (atelier_i + 1) % ATELIER_ROWS.size()
					sfx.play("menu")
				elif a in ["left", "right"]:
					_atelier_change(-1 if a == "left" else 1)
				elif a == "ok":
					if ATELIER_ROWS[atelier_i] == "TERMINER":
						atelier_p = -1
						sfx.play("ok")
					else:
						_atelier_change(1)
				elif a in ["back", "back_pad", "quit"]:
					atelier_p = -1
					sfx.play("menu")
				return
			if a in ["left", "right", "up", "down"]:
				if not ready_p[who]:
					# liste en deux colonnes : haut/bas dans la colonne,
					# gauche/droite pour passer d'une colonne à l'autre
					var n := MechData.CLASSES.size()
					var half := int(ceil(n / 2.0))
					var cur: int = sel[who][1]
					var col := cur / half
					var row := cur % half
					if a in ["up", "down"]:
						var len_c := half if col == 0 else n - half
						row = (row + (len_c - 1 if a == "up" else 1)) % len_c
					else:
						col = 1 - col
						row = mini(row, (half if col == 0 else n - half) - 1)
					sel[who][1] = col * half + row
					sfx.play("menu")
					_make_preview()
					if net_on:
						_send_pick()
			elif a == "ok" and net_on:
				ready_p[who] = true
				sfx.play("ok")
				_send_pick()
				_net_try_start()
			elif a == "ok":
				ready_p[who] = true
				sfx.play("ok")
				var all_ready := true
				for pp in fighters():
					if _is_human(pp) and not ready_p[pp]:
						all_ready = false
				if all_ready:
					if range_mode:
						_start_range()
					else:
						_go_vote()
			elif a == "steam_invite":
				_open_invite()
			elif a == "friends_close":
				friends_open = false
			elif a in ["ar_up", "ar_down", "teams", "goal", "time"] and (not net_on or net.is_host):
				if a == "teams":
					teams = not teams
				elif a == "goal":
					goal_i = (goal_i + 1) % GOALS.size()
					_save_settings()
				elif a == "time":
					time_i = (time_i + 1) % TIMES.size()
					_save_settings()
				else:
					arena_id = (arena_id + (1 if a == "ar_up" else Arena.NAMES.size() - 1)) % Arena.NAMES.size()
				sfx.play("menu")
				if net_on:
					net.send(["arena", arena_id, teams, goal_i, time_i])
			elif a in ["nf_up", "nf_down"] and not net_on:
				n_fighters = clampi(n_fighters + (1 if a == "nf_up" else -1), 2, 4 if versus else 5)
				sfx.play("menu")
				_make_preview()
			elif a == "ok_all":
				ready_p = [true, true, true, true]
				sfx.play("ok")
				if range_mode:
					_start_range()
				else:
					_go_vote()
			elif a in ["back", "back_pad", "quit"]:
				if ready_p[who]:
					ready_p[who] = false
					if net_on:
						_send_pick()
				elif net_on:
					_go_online()
				else:
					var o := _origin_sub()
					_go_title_to(o[0], o[1])
				sfx.play("menu")
		"result":
			if a == "ok" and net_on:
				_go_select() # revanche : on choisit à nouveau, puis l'hôte relance
			elif a == "ok":
				_start_match()
			elif a == "hangar":
				_go_select() # retour au hangar avec les mêmes réglages
			elif a in ["back", "back_pad", "quit"] and net_on:
				_go_online()
			elif a in ["back", "back_pad", "quit"]:
				var o := _origin_sub()
				_go_title_to(o[0], o[1])


# ================================================================ dessin de l'interface
# Tout est dessiné dans un repère virtuel de 270 px de haut, agrandi d'un
# facteur k. Le texte, lui, est rendu à sa vraie taille : il reste net.

func _txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var kk := k * grp_s
	var org := hud_px + grp_o * k * (1.0 - grp_s)
	var fs := maxi(6, int(round(size * kk)))
	var w := width * kk if width > 0.0 else -1.0
	var p := pos * kk + org
	# contour noir seulement pour les textes clairs : sur un texte sombre
	# (case sélectionnée orange, bouton clair), il bave et rend le mot flou
	if col.get_luminance() > 0.35:
		ui.draw_string_outline(font, p, s, align, w, fs, maxi(2, int(k * 1.6)), Color(0, 0, 0, 0.9))
	ui.draw_string(font, p, s, align, w, fs, col)
	ui.draw_set_transform(org, 0.0, Vector2(kk, kk))


func _bar(r: Rect2, v: float, ghost: float, col: Color) -> void:
	ui.draw_rect(r.grow(1), Color(0, 0, 0, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ghost, 0, 1), r.size.y)), Color(1, 1, 1, 0.85))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), col)
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), 1)), col.lightened(0.4))


## Bouton cliquable.
func _button(r: Rect2, label: String, action: String, col := Color(1, 0.85, 0.3)) -> void:
	var over := _hit(r, action)
	ui.draw_rect(r.grow(1), Color(0.36, 0.34, 0.37))
	ui.draw_rect(r, MENU_ORANGE if over else Color(0.02, 0.02, 0.03, 0.92))
	_bevel(r, Color(1, 1, 1, 0.22), Color(0, 0, 0, 0.6), 1.0)
	_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4), label, 10, Color(0.05, 0.04, 0.03) if over else Color(0.92, 0.92, 0.92), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_ui() -> void:
	var real := ui.get_viewport_rect().size
	k = real.y / VIRTUAL_H
	var size := real / k
	ui_size = size
	hits.clear()
	ui.draw_set_transform(hud_px, 0.0, Vector2(k, k))
	match mode:
		"title": _draw_title(size)
		"vote": _draw_vote(size)
		"options": _draw_options(size)
		"split": _draw_split(size)
		"controls": _draw_controls(size)
		"defis": _draw_defis(size)
		"garage": _draw_garage(size)
		"select":
			_draw_select(size)
			if atelier_p >= 0:
				_draw_atelier(size)
		"online": _draw_online(size)
		_: _draw_hud(size)
	if friends_open and mode in ["select", "online"]:
		hits.clear() # panneau modal : seuls ses boutons répondent
		_draw_friends(size)
	if tuto and mode in ["intro", "fight", "ko"]:
		_draw_tuto(size)
	if range_mode and mode in ["intro", "fight", "ko"]:
		_draw_range(size)
	if match_left > 0 and mode in ["intro", "fight", "ko"] and not tuto and not range_mode:
		# chrono du match en haut au centre
		var sec := int(ceil(match_left / float(TICK_RATE)))
		var tc := Color(1, 0.3, 0.2) if sec <= 30 and int(mode_t * 3.0) % 2 == 0 else Color(1, 0.8, 0.45)
		var cr := Rect2(size.x * 0.5 - 22, 2, 44, 13)
		ui.draw_rect(cr, Color(0.02, 0.02, 0.03, 0.8))
		_txt(Vector2(cr.position.x, cr.position.y + 11), "%d:%02d" % [sec / 60, sec % 60], 10, tc, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	_draw_unlock_toast(size)
	if msg_t > 0.0 and message != "" and mode not in ["title", "controls", "defis", "select", "online"]:
		_banner(size, message, sub_message)
	if mode == "result":
		_draw_stats(size)
		_button(Rect2(size.x / 2 - 165, size.y * 0.42 + 40, 100, 20), "REVANCHE", "act:ok")
		_button(Rect2(size.x / 2 - 55, size.y * 0.42 + 40, 110, 20), "CHANGER DE MECHA", "act:hangar")
		_button(Rect2(size.x / 2 + 65, size.y * 0.42 + 40, 100, 20), "MENU", "act:back")
	if paused:
		ui.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
		if pause_page == "options":
			_draw_options(size)
		elif pause_page == "controls":
			_draw_controls(size)
		else:
			var pv := _pause_ids()
			pause_i = clampi(pause_i, 0, pv.size() - 1)
			var pr := Rect2(size.x / 2 - 100, size.y * 0.5 - pv.size() * 9.0 - 4, 200, pv.size() * 18.0 + 8)
			_hazard_bands(size)
			_panel(pr, "PAUSE")
			for i in pv.size():
				var r := Rect2(pr.position.x + 4, pr.position.y + 4 + i * 18.0, pr.size.x - 8, 16)
				var over := _hit(r, "pause:%d" % i)
				if over and pad_ptr_t <= 0.0 and not pad_used:
					pause_i = i
				var sel_i := i == pause_i
				ui.draw_rect(r, MENU_ORANGE if sel_i else Color(0.06, 0.06, 0.07))
				_bevel(r, Color(1, 1, 1, 0.18), Color(0, 0, 0, 0.6), 1.0)
				_txt(Vector2(r.position.x, r.position.y + 12), PAUSE_NAMES[pv[i]], 11, Color(0.05, 0.04, 0.03) if sel_i else Color(0.92, 0.92, 0.92), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			_nav_hint(size)
	if pad_used and pad_ptr_t <= 0.0 and _focus_mode() and not hits.is_empty():
		# cadre de sélection à la manette : équerres orange qui pulsent
		var fi := _focus_idx()
		if fi < 0:
			_focus_snap()
			fi = _focus_idx()
		if fi >= 0:
			var fr: Rect2 = hits[fi][0].grow(2.0)
			var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
			var fc := Color(1, 0.75, 0.25, pulse)
			ui.draw_rect(fr, Color(1, 1, 1, 0.08))
			var k := minf(6.0, minf(fr.size.x, fr.size.y) * 0.45)
			for cn in [fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x, fr.end.y)]:
				var sx := 1.0 if cn.x == fr.position.x else -1.0
				var sy := 1.0 if cn.y == fr.position.y else -1.0
				ui.draw_line(cn, cn + Vector2(k * sx, 0), fc, 2.0)
				ui.draw_line(cn, cn + Vector2(0, k * sy), fc, 2.0)
			ui.draw_rect(fr, Color(1, 0.75, 0.25, 0.35 * pulse), false, 1.0)
	if pad_ptr_t > 0.0 and _pad_ptr_allowed():
		# pointeur de la manette : flèche nette avec contour
		var c := mouse_v
		var pts := PackedVector2Array([c, c + Vector2(0, 11), c + Vector2(3, 8), c + Vector2(6, 13), c + Vector2(8, 12), c + Vector2(5, 7), c + Vector2(9, 7)])
		ui.draw_colored_polygon(pts, Color(1, 1, 1, minf(1.0, pad_ptr_t * 2.0)))
		var outline := pts.duplicate()
		outline.append(c)
		ui.draw_polyline(outline, Color(0, 0, 0, minf(1.0, pad_ptr_t * 2.0)), 1.0)
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Bandeau d'annonce (manche, combat, K.O., victoire) : bande noire bordée
## de rayures de danger, texte italique en métal usé qui glisse en place.
func _banner(size: Vector2, title: String, sub: String) -> void:
	var cy := size.y * 0.4
	var bh := 34.0 if sub == "" else 46.0
	var op := _ease_out_ui(clampf(mode_t / 0.18, 0.0, 1.0))
	var band := Rect2(0, cy - bh / 2 * op, size.x, bh * op)
	ui.draw_rect(band, Color(0.02, 0.02, 0.025, 0.86))
	for e in 2:
		var y := band.position.y - 3.0 if e == 0 else band.end.y
		var off := fmod(mode_t * (30.0 if e == 0 else -30.0), 14.0)
		var x := -14.0 + off
		while x < size.x + 14.0:
			ui.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 3), Vector2(x + 5, y), Vector2(x + 9, y), Vector2(x + 4, y + 3)]), Color(0.95, 0.65, 0.1))
			x += 14.0
	if op < 1.0:
		return
	# le titre arrive de la gauche et freine
	var slide := _ease_out_ui(clampf((mode_t - 0.12) / 0.25, 0.0, 1.0))
	var dx := (1.0 - slide) * -size.x * 0.4
	var ty := cy + (8.0 if sub == "" else 2.0)
	for j in range(4, 0, -1):
		_txt_sk(Vector2(dx + j * 0.6, ty + j * 0.6), title, 28, Color(0.18, 0.12, 0.08), size.x, ty, false)
	_txt_sk(Vector2(dx, ty), title, 28, Color(0.66, 0.58, 0.44), size.x, ty, true)
	_txt_sk(Vector2(dx - 0.4, ty - 1.0), title, 28, Color(0.95, 0.92, 0.84, 0.75), size.x, ty, false)
	if sub != "":
		ui.draw_rect(Rect2(size.x / 2 - 90, ty + 5, 180, 1), MENU_ORANGE)
		_txt(Vector2(-dx, ty + 16), sub, 9, Color(1, 0.6, 0.2), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _menu_label(id: String) -> String:
	match id:
		"solo": return "1 JOUEUR  -  CONTRE L'IA"
		"versus": return "2 JOUEURS  -  ECRAN PARTAGE"
		"online": return "EN LIGNE  -  STEAM / LAN / IP"
		"diff": return "IA : < %s >" % DIFF_NAMES[difficulty]
		"volume": return "VOLUME : < %d / 10 >" % volume
		"music": return "MUSIQUE : < %d / 10 >" % music_vol
		"sfx": return "EFFETS : < %d / 10 >" % sfx_vol
		"sens": return "SENSIBILITE VISEE : < %d / 10 >" % sens
		"pixels": return "PIXELS : < %s >" % SHRINK_NAMES[SHRINK - 1]
		"full": return "PLEIN ECRAN : %s" % ("OUI" if fullscreen else "NON")
		"controls": return "COMMANDES"
		"quit": return "QUITTER"
	return id


func _draw_settings_line(size: Vector2, y: float) -> void:
	var ids := ["volume", "music", "sens", "full"]
	for j in 4:
		var i: int = MENU.find(ids[j])
		var r := Rect2(size.x / 2 - 226 + j * 114, y, 110, 18)
		var over := _hit(r, "menu:%d" % i)
		ui.draw_rect(r, Color(0, 0, 0, 0.6))
		if over:
			ui.draw_rect(r, Color(1, 0.85, 0.3), false, 1.0)
		var label := _menu_label(ids[j]).replace("< ", "").replace(" >", "").replace("SENSIBILITE VISEE", "VISEE").replace(" / 10", "")
		_txt(Vector2(r.position.x, y + 13), label, 9, Color(1, 0.85, 0.3) if over else Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if ids[j] != "full":
			_pm_buttons(r, i)


## Boutons - et + bien visibles, de chaque côté d'un réglage.
func _pm_buttons(r: Rect2, i: int) -> void:
	var s := r.size.y - 4.0
	for side in [0, 1]:
		var b := Rect2(r.position.x + 2 if side == 0 else r.end.x - 2 - s, r.position.y + 2, s, s)
		var over := _hit(b, ("menuL:%d" if side == 0 else "menuR:%d") % i)
		ui.draw_rect(b, Color(1, 0.85, 0.3, 0.9) if over else Color(0.25, 0.2, 0.3, 0.9))
		_txt(Vector2(b.position.x, b.position.y + s - 3), "-" if side == 0 else "+", 11, Color(0, 0, 0) if over else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s)


## Logo : lettres épaisses en italique, métal usé extrudé, sous-titre rouge.
func _logo(size: Vector2, y: float, fs: int) -> void:
	# extrusion : couches sombres décalées
	for j in range(7, 0, -1):
		var t := float(j) / 7.0
		_txt_sk(Vector2(j * 0.7, y + j * 0.7), "DEADFRAME", fs, Color(0.16 + 0.1 * (1.0 - t), 0.11, 0.08), size.x, y, false)
	# métal : base sable, reflets clairs décalés vers le haut
	_txt_sk(Vector2(0, y), "DEADFRAME", fs, Color(0.62, 0.55, 0.42), size.x, y, true)
	_txt_sk(Vector2(-0.4, y - 1.0), "DEADFRAME", fs, Color(0.93, 0.9, 0.82, 0.75), size.x, y, false)
	_txt_sk(Vector2(-0.8, y - 1.8), "DEADFRAME", fs, Color(1, 1, 0.97, 0.35), size.x, y, false)
	# rayures d'usure sur le logo
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	for i2 in 18:
		var px := size.x * 0.5 + rng2.randf_range(-130, 130)
		var py := y - rng2.randf_range(4, 30)
		ui.draw_line(Vector2(px, py), Vector2(px + rng2.randf_range(3, 9), py + rng2.randf_range(-1, 1)), Color(0.35, 0.3, 0.25, 0.5), 1.0)


## Texte en italique (cisaillé autour de la ligne y0).
func _txt_sk(pos: Vector2, t: String, sz: int, col: Color, width: float, y0: float, outline: bool) -> void:
	var sk := 0.32
	ui.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-sk, 1), Vector2(sk * y0 * k, 0)))
	var fs := maxi(6, int(round(sz * k)))
	if outline:
		ui.draw_string_outline(font, pos * k, t, HORIZONTAL_ALIGNMENT_CENTER, width * k, fs, maxi(2, int(k * 1.6)), Color(0, 0, 0, 0.9))
	ui.draw_string(font, pos * k, t, HORIZONTAL_ALIGNMENT_CENTER, width * k, fs, col)
	ui.draw_set_transform(hud_px, 0.0, Vector2(k, k))


## Panneau de menu : cadre gris biseauté sur fond noir.
func _panel(r: Rect2, title := "") -> void:
	ui.draw_rect(r.grow(3), Color(0.3, 0.29, 0.31))
	ui.draw_rect(r.grow(2), Color(0.12, 0.11, 0.12))
	ui.draw_rect(r, Color(0.02, 0.02, 0.03, 0.94))
	_bevel(r.grow(1), Color(0.55, 0.53, 0.56), Color(0.08, 0.08, 0.09), 1.0)
	if title != "":
		_txt(Vector2(r.position.x + 4, r.position.y - 7), title, 18, Color(0.95, 0.95, 0.95))
		ui.draw_rect(Rect2(r.position.x + 2, r.position.y - 4, 86, 2), MENU_ORANGE)


func _draw_title(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.01, 0.01, 0.015, 0.45))
	# dégradé sombre à gauche, derrière la liste
	for g in 12:
		ui.draw_rect(Rect2(g * 20.0, 0, 20, size.y), Color(0, 0, 0, 0.5 * (1.0 - g / 12.0)))
	_hazard_bands(size)
	var flick := sin(mode_t * 13.0) > 0.97 or fmod(mode_t, 4.3) < 0.06
	if not flick:
		_logo(size, 58.0, 44)
	if title_sub != "":
		_menu_list(size, SUB_IDS[title_sub], MENU_NAMES, 98.0, MENU_NAMES[title_sub])
	else:
		_menu_list(size, MAIN_IDS, MENU_NAMES, 98.0, "MENU")
	_txt(Vector2(size.x - 120, size.y - 22), "V " + GAME_VERSION, 7, Color(0.5, 0.5, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, 110)


func _pause_ids() -> Array:
	var out := []
	for id in PAUSE_IDS:
		if id == "hangar" and (net_on or tuto):
			continue
		out.append(id)
	return out


func _pause_do(id: String) -> void:
	sfx.play("ok")
	match id:
		"resume":
			_unpause()
		"hangar":
			_unpause()
			_go_select()
		"options":
			pause_page = "options"
			menu_i = 0
		"controls":
			pause_page = "controls"
			bind_wait = []
		"title":
			_go_title()


func _unpause() -> void:
	paused = false
	pause_page = ""
	bind_wait = []
	get_tree().paused = false


func _vis_menu() -> Array:
	if paused and pause_page == "options":
		return OPT_IDS
	if mode == "split":
		return SPLIT_IDS
	if mode == "options":
		return OPT_IDS
	return SUB_IDS[title_sub] if title_sub != "" else MAIN_IDS


## Liste de gros boutons animée : le panneau s'ouvre comme un volet,
## les boutons glissent un par un, la sélection a des rayures qui défilent.
func _menu_list(size: Vector2, ids: Array, names: Dictionary, y0: float, title := "SYSTEME") -> void:
	var rh := 15.0
	var full := Rect2(28, y0, 190, ids.size() * rh + 8)
	var open := _ease_out_ui(clampf(mode_t / 0.25, 0.0, 1.0))
	var pr := Rect2(full.position.x, full.position.y, full.size.x * open, full.size.y)
	_panel(pr, title if open >= 1.0 else "")
	if open < 1.0:
		for kk in 4:
			ui.draw_rect(Rect2(pr.end.x - 1, pr.position.y + randf() * pr.size.y, 2, 2), Color(1, 0.8, 0.4))
		return
	menu_i = clampi(menu_i, 0, ids.size() - 1)
	for i in ids.size():
		var id: String = ids[i]
		var slide := _ease_out_ui(clampf((mode_t - 0.25 - i * 0.04) / 0.18, 0.0, 1.0))
		if slide <= 0.0:
			continue
		var r := Rect2(pr.position.x + 4, pr.position.y + 4 + i * rh, pr.size.x - 8, rh - 2)
		var over := _hit(r, "menu:%d" % i)
		if over and menu_i != i and pad_ptr_t <= 0.0 and not pad_used:
			menu_i = i
		var sel_i := i == menu_i
		if sel_i:
			# barre orange qui se déploie, rayures de danger qui défilent
			var w := r.size.x * _ease_out_ui(clampf(fmod(mode_t, 1000.0) * 6.0, 0.0, 1.0))
			ui.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), MENU_ORANGE)
			var off := fmod(mode_t * 30.0, 12.0)
			var x := r.position.x - 12.0 + off
			while x < r.end.x:
				var a := maxf(x, r.position.x)
				var b := minf(x + 5.0, r.end.x)
				if b > a:
					ui.draw_rect(Rect2(a, r.end.y - 1.5, b - a, 1.5), Color(0.1, 0.06, 0.02, 0.6))
				x += 12.0
			if int(mode_t * 4) % 2 == 0:
				ui.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x - 9, r.position.y + 2), Vector2(r.position.x - 4, r.position.y + r.size.y * 0.5), Vector2(r.position.x - 9, r.end.y - 2)]), MENU_ORANGE)
		elif i % 2 == 0:
			ui.draw_rect(r, Color(1, 1, 1, 0.025))
		var tc := Color(0.05, 0.04, 0.03) if sel_i else Color(0.9, 0.9, 0.9, slide)
		_txt(Vector2(r.position.x + 3 - (1.0 - slide) * 30.0, r.position.y + 10), "%02d" % (i + 1), 7, Color(0.25, 0.12, 0.03) if sel_i else Color(0.5, 0.5, 0.55, slide))
		_txt(Vector2(r.position.x + 18 - (1.0 - slide) * 30.0, r.position.y + 10.5), names[id], 11, tc)
	_nav_hint(size)
	# ligne de balayage
	var sy := pr.position.y + fmod(mode_t * 40.0, pr.size.y)
	ui.draw_rect(Rect2(pr.position.x, sy, pr.size.x, 1), Color(1, 0.6, 0.2, 0.12))


## Coupe un texte en lignes d'au plus n caractères.
func _wrap(t: String, n: int) -> Array:
	var out := []
	var cur := ""
	for w in t.split(" "):
		if cur.length() + w.length() + 1 > n and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = w if cur == "" else cur + " " + w
	if cur != "":
		out.append(cur)
	return out


## Bandeau du bas : les commandes des menus, avec les boutons de la manette.
func _nav_hint(size: Vector2) -> void:
	var y := size.y - 14.0
	ui.draw_rect(Rect2(0, y - 3, size.x, 17), Color(0, 0, 0, 0.55))
	ui.draw_rect(Rect2(0, y - 3, size.x, 1), Color(1, 0.45, 0.08, 0.5))
	var ps := _pad_is_ps(0)
	var x := 28.0
	for it in [[JOY_BUTTON_DPAD_UP, "CHOISIR"], [JOY_BUTTON_A, "VALIDER"], [JOY_BUTTON_B, "RETOUR"]]:
		_pad_glyph(Vector2(x + 5, y + 5), it[0], ps, 5.0)
		_txt(Vector2(x + 13, y + 8), it[1], 7, Color(0.8, 0.8, 0.84))
		x += 70.0
	_txt(Vector2(size.x - 272, y + 8), "SOURIS : CLIC / CLIC DROIT   CLAVIER : FLECHES / ENTREE / ECHAP", 6, Color(0.55, 0.55, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 262)


func _ease_out_ui(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


## Bandes de danger qui défilent en haut et en bas de l'écran (menus).
func _hazard_bands(size: Vector2) -> void:
	return
	for e in 2:
		var y := 0.0 if e == 0 else size.y - 6.0
		ui.draw_rect(Rect2(0, y, size.x, 6), Color(0.08, 0.07, 0.06, 0.95))
		var off := fmod(mode_t * (18.0 if e == 0 else -18.0), 16.0)
		var x := -16.0 + off
		while x < size.x + 16.0:
			ui.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 6), Vector2(x + 6, y), Vector2(x + 11, y), Vector2(x + 5, y + 6)]), Color(0.95, 0.7, 0.1, 0.85))
			x += 16.0


## ÉCRAN SCINDÉ : combien de joueurs ?
func _draw_split(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.01, 0.01, 0.015, 0.6))
	_hazard_bands(size)
	_txt(Vector2(0, 60), "ECRAN SCINDE", 22, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	ui.draw_rect(Rect2(size.x / 2 - 60, 64, 120, 2), MENU_ORANGE)
	_menu_list(size, SPLIT_IDS, {"p2": "2 JOUEURS", "p3": "3 JOUEURS", "p4": "4 JOUEURS", "back": "RETOUR"}, 84.0)
	var pads := Input.get_connected_joypads().size()
	var need := ["", "", "J1 clavier + souris, J2 clavier droit (ou manettes)", "J3 a la manette", "J3 et J4 a la manette"]
	var id: String = SPLIT_IDS[clampi(menu_i, 0, SPLIT_IDS.size() - 1)]
	if id != "back":
		var nn := int(id.substr(1))
		_txt(Vector2(0, 186), need[nn], 8, Color(1, 0.75, 0.45), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(0, 198), "MANETTES BRANCHEES : %d" % pads, 8, Color(0.75, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Écran OPTIONS : une ligne par réglage, valeur entre deux grosses flèches.
func _draw_options(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.01, 0.01, 0.015, 0.6))
	_hazard_bands(size)
	var pr := Rect2(size.x / 2 - 150, 52, 300, OPT_IDS.size() * 24.0 + 8)
	_panel(pr, "OPTIONS")
	menu_i = clampi(menu_i, 0, OPT_IDS.size() - 1)
	var labels := {"diff": "DIFFICULTE IA", "volume": "VOLUME GENERAL", "music": "MUSIQUE", "sfx": "EFFETS", "sens": "VISEE", "pixels": "PIXELS", "full": "PLEIN ECRAN", "back": "RETOUR"}
	for i in OPT_IDS.size():
		var id: String = OPT_IDS[i]
		var r := Rect2(pr.position.x + 4, pr.position.y + 4 + i * 24.0, pr.size.x - 8, 20)
		_hit(r, "menu:%d" % i)
		var sel_i := i == menu_i
		ui.draw_rect(r, MENU_ORANGE if sel_i else Color(0.06, 0.06, 0.07))
		_bevel(r, Color(1, 1, 1, 0.18), Color(0, 0, 0, 0.6), 1.0)
		var tc := Color(0.05, 0.04, 0.03) if sel_i else Color(0.92, 0.92, 0.92)
		if id == "back":
			_txt(Vector2(r.position.x, r.position.y + 15), labels[id], 12, tc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		_txt(Vector2(r.position.x + 8, r.position.y + 15), labels[id], 11, tc)
		var val := ""
		match id:
			"diff": val = DIFF_NAMES[difficulty]
			"volume": val = "%d / 10" % volume
			"music": val = "%d / 10" % music_vol
			"sfx": val = "%d / 10" % sfx_vol
			"sens": val = "%d / 10" % sens
			"pixels": val = SHRINK_NAMES[SHRINK - 1]
			"full": val = "OUI" if fullscreen else "NON"
		var mi := MENU.find(id)
		var ax := r.end.x - 136
		for side in 2:
			var b := Rect2(ax if side == 0 else r.end.x - 26, r.position.y + 2, 22, 16)
			var over := _hit(b, ("menuL:%d" if side == 0 else "menuR:%d") % mi)
			ui.draw_rect(b, Color(1, 1, 1) if over else Color(0.15, 0.15, 0.17))
			ui.draw_rect(b, Color(0.5, 0.5, 0.52), false, 1.0)
			var tri := PackedVector2Array([b.get_center() + Vector2(-4, 0), b.get_center() + Vector2(3, -5), b.get_center() + Vector2(3, 5)]) if side == 0 else PackedVector2Array([b.get_center() + Vector2(4, 0), b.get_center() + Vector2(-3, -5), b.get_center() + Vector2(-3, 5)])
			ui.draw_colored_polygon(tri, Color(0.05, 0.05, 0.06) if over else Color(1, 0.6, 0.2))
		_txt(Vector2(ax + 24, r.position.y + 15), val, 11, tc, HORIZONTAL_ALIGNMENT_CENTER, r.end.x - 26 - ax - 24)
		# jauge pour les réglages numériques
		if id in ["volume", "music", "sfx", "sens"]:
			var vv: int = {"volume": volume, "music": music_vol, "sfx": sfx_vol, "sens": sens}[id]
			for kk in 10:
				ui.draw_rect(Rect2(ax + 28 + kk * 8.0, r.position.y + 17, 6, 2), (Color(0.05, 0.04, 0.03) if sel_i else Color(1, 0.6, 0.2)) if kk < vv else Color(0.3, 0.3, 0.32))
	_txt(Vector2(0, pr.end.y + 14), MAIN_DESC[OPT_IDS[menu_i]], 9, Color(1, 0.75, 0.45), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_txt(Vector2(0, size.y - 8), "HAUT/BAS : choisir   GAUCHE/DROITE ou CLIC SUR LES FLECHES : regler   MOLETTE : regler   ECHAP : retour", 8, Color(0.7, 0.65, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_controls(size: Vector2) -> void:
	_stripes(Rect2(0, 0, size.x, size.y), Color(0.13, 0.12, 0.14, 0.95))
	_txt(Vector2(28, 22), "COMMANDES", 18, Color(0.95, 0.95, 0.95))
	ui.draw_rect(Rect2(28, 25, 96, 2), MENU_ORANGE)
	_button(Rect2(size.x - 218, 8, 100, 14), "PAR DEFAUT", "binds_reset")
	_button(Rect2(size.x - 112, 8, 100, 14), "RETOUR", "act:back")
	# onglets : clavier J1, clavier J2, manettes 1 à 4
	var jl := Input.get_connected_joypads()
	ctrl_tab = clampi(ctrl_tab, 0, 5)
	var tabs := ["J1 CLAVIER + SOURIS", "J2 CLAVIER DROIT", "MANETTE 1", "MANETTE 2", "MANETTE 3", "MANETTE 4"]
	var tx := 28.0
	for t in tabs.size():
		var on: bool = t < 2 or t - 2 < jl.size()
		var tw := 92.0 if t < 2 else 58.0
		var tr := Rect2(tx, 34, tw - 3.0, 12)
		var over := _hit(tr, "ctrltab:%d" % t)
		ui.draw_rect(tr, MENU_ORANGE if t == ctrl_tab else (Color(0.3, 0.3, 0.32) if over else Color(0.1, 0.1, 0.12)))
		_bevel(tr, Color(1, 1, 1, 0.18), Color(0, 0, 0, 0.6), 1.0)
		_txt(Vector2(tr.position.x, tr.position.y + 9), tabs[t], 7, Color(0.05, 0.04, 0.03) if t == ctrl_tab else (Color(0.9, 0.9, 0.92) if on else Color(0.45, 0.45, 0.5)), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		tx += tw
	var body := Rect2(28, 56, size.x - 56, size.y - 82)
	_panel(body)
	if ctrl_tab < 2:
		_controls_keys(body, ctrl_tab)
	else:
		pad_tab = ctrl_tab - 2
		_controls_pad(body, pad_tab)
	_txt(Vector2(0, size.y - 18), "Clic sur une action (ou un bouton de la manette), puis la nouvelle touche.   < > : onglet", 7, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Une ligne d'action : nom à gauche, touche dans une pastille à droite.
func _bind_row(r: Rect2, slot: int, i: int, label: String, glyph := -1) -> void:
	var id := "bind:%d:%d" % [slot, i]
	var over := _hit(r, id)
	var waiting: bool = bind_wait.size() == 2 and bind_wait[0] == slot and bind_wait[1] == i
	var hl: bool = pad_hl >= 0 and glyph == pad_hl
	if over and glyph >= 0:
		pad_hl_next = glyph
	if waiting or over or hl:
		ui.draw_rect(r, MENU_ORANGE if over and not waiting else Color(1, 0.85, 0.3, 0.3))
	elif i % 2 == 0:
		ui.draw_rect(r, Color(1, 1, 1, 0.03))
	var tcol := Color(0.05, 0.04, 0.03) if over and not waiting else Color(0.92, 0.92, 0.92)
	_txt(Vector2(r.position.x + 4, r.position.y + r.size.y - 3), PlayerInput.NAMES[i], 8, tcol)
	var kt := label
	if waiting:
		kt = "APPUIE..." if int(mode_t * 3) % 2 == 0 else ""
	var gx := r.position.x + r.size.x * 0.55
	if glyph >= 0 and not waiting:
		var is_dpad := glyph >= JOY_BUTTON_DPAD_UP and glyph <= JOY_BUTTON_DPAD_RIGHT
		_pad_glyph(Vector2(gx + (6.0 if is_dpad else 14.0), r.position.y + r.size.y * 0.5), glyph, _pad_is_ps(pad_tab), 4.8)
		if not is_dpad:
			return
		gx += 14.0
	var kw := minf(8.0 + kt.length() * 4.2, r.end.x - gx - 4)
	var kr := Rect2(gx, r.position.y + 1.5, kw, r.size.y - 3)
	ui.draw_rect(kr, Color(0.85, 0.85, 0.82) if not waiting else Color(1, 0.85, 0.3))
	_txt(Vector2(kr.position.x, kr.end.y - 2.2), kt, 7, Color(0.05, 0.05, 0.06), HORIZONTAL_ALIGNMENT_CENTER, kw)


func _controls_keys(body: Rect2, sc: int) -> void:
	var n := PlayerInput.NAMES.size()
	var half := int(ceil(n / 2.0))
	var cw := (body.size.x - 24.0) / 2.0
	for i in n:
		var col := i / half
		var row := i % half
		var r := Rect2(body.position.x + 8 + col * (cw + 8.0), body.position.y + 8 + row * 15.0, cw, 13)
		var keys := []
		for kk in PlayerInput.SCHEMES[sc][i]:
			keys.append(PlayerInput.key_label(kk))
		var kt := " / ".join(keys)
		if kt == "":
			kt = "SOURIS" if (sc == 0 and i >= 10 and i <= 13) else "-"
		_bind_row(r, sc, i, kt)


## Écran d'une manette : liste des actions à gauche, manette dessinée à droite,
## chaque bouton relié à ce qu'il fait.
func _controls_pad(body: Rect2, pt: int) -> void:
	var jl := Input.get_connected_joypads()
	var ps := _pad_is_ps(pt)
	var pname := Input.get_joy_name(jl[pt]).to_upper().substr(0, 30) if pt < jl.size() else "NON BRANCHEE"
	_txt(Vector2(body.position.x + 8, body.position.y + 11), pname, 7, Color(0.7, 1, 0.5) if pt < jl.size() else Color(0.6, 0.45, 0.4))
	pad_hl = pad_hl_next
	pad_hl_next = -1
	var binds: Dictionary = PlayerInput.PAD_BINDS[pt]
	var row := 0
	for i in PlayerInput.PAD_ACTIONS:
		var r := Rect2(body.position.x + 6, body.position.y + 16 + row * 13.0, 168, 12)
		row += 1
		var codes: Array = binds.get(i, [])
		var kt := PlayerInput.pad_label(codes[0], ps) if codes.size() > 0 else "-"
		_bind_row(r, 10 + pt, i, kt, codes[0] if codes.size() > 0 else -1)
	# la manette
	var c := Vector2(body.position.x + 268, body.position.y + 90)
	_draw_pad(c, ps, binds)
	_txt(Vector2(c.x - 100, body.end.y - 6), "STICK G : DEPLACEMENT     STICK D : VISEE", 7, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 200)


## PlayStation (symboles) ou Xbox (lettres) d'après le nom de la manette.
func _pad_is_ps(pt: int) -> bool:
	var jl := Input.get_connected_joypads()
	if pt >= jl.size():
		return false
	var n := Input.get_joy_name(jl[pt]).to_lower()
	for w in ["ps", "dualshock", "dualsense", "sony", "wireless controller"]:
		if n.contains(w):
			return true
	return false


## Petite icône d'un bouton de manette.
func _pad_glyph(at: Vector2, code: int, ps: bool, r: float) -> void:
	var face := {JOY_BUTTON_A: [Color(0.35, 0.6, 1.0) if ps else Color(0.35, 0.85, 0.3), "A"],
		JOY_BUTTON_B: [Color(1.0, 0.35, 0.35), "B"], JOY_BUTTON_X: [Color(1.0, 0.5, 0.8) if ps else Color(0.35, 0.55, 1.0), "X"],
		JOY_BUTTON_Y: [Color(0.35, 0.9, 0.6) if ps else Color(1.0, 0.85, 0.25), "Y"]}
	if code in face:
		var col: Color = face[code][0]
		ui.draw_circle(at, r, Color(0.08, 0.08, 0.1))
		ui.draw_arc(at, r, 0, TAU, 14, col, 1.0)
		if ps:
			var q := r * 0.5
			match code:
				JOY_BUTTON_A:
					ui.draw_line(at - Vector2(q, q), at + Vector2(q, q), col, 1.2)
					ui.draw_line(at + Vector2(-q, q), at + Vector2(q, -q), col, 1.2)
				JOY_BUTTON_B:
					ui.draw_arc(at, q, 0, TAU, 12, col, 1.2)
				JOY_BUTTON_X:
					ui.draw_rect(Rect2(at - Vector2(q, q), Vector2(q, q) * 2.0), col, false, 1.2)
				JOY_BUTTON_Y:
					ui.draw_polyline(PackedVector2Array([at + Vector2(0, -q), at + Vector2(q, q * 0.8), at + Vector2(-q, q * 0.8), at + Vector2(0, -q)]), col, 1.2)
		else:
			_txt(Vector2(at.x - r, at.y + r * 0.6), face[code][1], int(r * 1.6), col, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
		return
	if code >= JOY_BUTTON_DPAD_UP and code <= JOY_BUTTON_DPAD_RIGHT:
		var d := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}
		var w := r * 0.55
		ui.draw_rect(Rect2(at - Vector2(w, r), Vector2(w * 2, r * 2)), Color(0.25, 0.25, 0.28))
		ui.draw_rect(Rect2(at - Vector2(r, w), Vector2(r * 2, w * 2)), Color(0.25, 0.25, 0.28))
		var dv: Vector2 = d[code]
		ui.draw_rect(Rect2(at + dv * r * 0.55 - Vector2(w, w), Vector2(w, w) * 2.0), Color(1, 0.75, 0.3))
		return
	var lab := PlayerInput.pad_label(code, ps)
	var bw := maxf(r * 2.4, 4.0 + lab.length() * r * 0.9)
	var br := Rect2(at - Vector2(bw * 0.5, r * 0.8), Vector2(bw, r * 1.6))
	ui.draw_rect(br, Color(0.08, 0.08, 0.1))
	ui.draw_rect(br, Color(0.75, 0.75, 0.8), false, 1.0)
	_txt(Vector2(br.position.x, br.end.y - r * 0.35), lab, int(maxf(6.0, r * 1.3)), Color(0.9, 0.9, 0.92), HORIZONTAL_ALIGNMENT_CENTER, bw)


## Manette dessinée, chaque bouton relié par un trait à son action.
func _draw_pad(c: Vector2, ps: bool, binds: Dictionary) -> void:
	var shell := Color(0.2, 0.2, 0.23)
	var edge := Color(0.5, 0.5, 0.55)
	# gâchettes et boutons de tranche
	for sd in [-1, 1]:
		ui.draw_rect(Rect2(c + Vector2(sd * 46 - 15, -50), Vector2(30, 9)), Color(0.28, 0.28, 0.3))
		ui.draw_rect(Rect2(c + Vector2(sd * 46 - 16, -40), Vector2(32, 6)), Color(0.32, 0.32, 0.35))
	# corps et poignées
	for sd in [-1, 1]:
		ui.draw_circle(c + Vector2(sd * 46, 20), 22, edge)
		ui.draw_circle(c + Vector2(sd * 46, 20), 21, shell)
	ui.draw_rect(Rect2(c + Vector2(-64, -35), Vector2(128, 52)), edge)
	ui.draw_rect(Rect2(c + Vector2(-63, -34), Vector2(126, 50)), shell)
	for sd in [-1, 1]:
		ui.draw_circle(c + Vector2(sd * 46, 20), 21, shell)
	ui.draw_rect(Rect2(c + Vector2(-14, -28), Vector2(28, 20)), Color(0.13, 0.13, 0.15))
	# positions des boutons
	var pos := {
		JOY_BUTTON_Y: c + Vector2(42, -22), JOY_BUTTON_A: c + Vector2(42, -2), JOY_BUTTON_X: c + Vector2(32, -12), JOY_BUTTON_B: c + Vector2(52, -12),
		JOY_BUTTON_DPAD_UP: c + Vector2(-42, -21), JOY_BUTTON_DPAD_DOWN: c + Vector2(-42, -3), JOY_BUTTON_DPAD_LEFT: c + Vector2(-51, -12), JOY_BUTTON_DPAD_RIGHT: c + Vector2(-33, -12),
		JOY_BUTTON_LEFT_STICK: c + Vector2(-20, 10), JOY_BUTTON_RIGHT_STICK: c + Vector2(20, 10),
		JOY_BUTTON_LEFT_SHOULDER: c + Vector2(-46, -37), JOY_BUTTON_RIGHT_SHOULDER: c + Vector2(46, -37),
		PlayerInput.PAD_AXIS + JOY_AXIS_TRIGGER_LEFT: c + Vector2(-46, -46), PlayerInput.PAD_AXIS + JOY_AXIS_TRIGGER_RIGHT: c + Vector2(46, -46),
		JOY_BUTTON_BACK: c + Vector2(-10, -24), JOY_BUTTON_START: c + Vector2(10, -24)}
	# sticks
	for sk in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		ui.draw_circle(pos[sk], 8, Color(0.08, 0.08, 0.1))
		ui.draw_circle(pos[sk], 6, Color(0.3, 0.3, 0.33))
	# actions par bouton
	var acts := {}
	for i in binds:
		for code in binds[i]:
			if not acts.has(code):
				acts[code] = []
			acts[code].append(PlayerInput.NAMES[i])
	acts[JOY_BUTTON_START] = ["PAUSE"]
	# étiquettes : colonne gauche et colonne droite, triées de haut en bas
	var left := []
	var right := []
	for code in pos:
		if not acts.has(code):
			continue
		(left if pos[code].x < c.x else right).append(code)
	left.sort_custom(func(a, b): return pos[a].y < pos[b].y)
	right.sort_custom(func(a, b): return pos[a].y < pos[b].y)
	for side in 2:
		var lst: Array = left if side == 0 else right
		for k2 in lst.size():
			var code: int = lst[k2]
			var bp: Vector2 = pos[code]
			var ly := c.y - 56.0 + k2 * (112.0 / maxf(1.0, lst.size() - 1.0)) if lst.size() > 1 else bp.y
			var lx := c.x - 80.0 if side == 0 else c.x + 80.0
			var hl: bool = pad_hl == code
			var lc := Color(1, 0.75, 0.3) if hl else Color(0.6, 0.6, 0.65, 0.8)
			ui.draw_line(bp, Vector2(lx + (6.0 if side == 0 else -6.0), ly), lc, 1.0)
			var lab := " + ".join(acts[code])
			var tw := 8.0 + lab.length() * 4.7
			var tr := Rect2(lx - tw if side == 0 else lx, ly - 5.0, tw, 10)
			var over := _hit(tr.grow(1), "padbtn:%d" % code)
			if over:
				pad_hl_next = code
			ui.draw_rect(tr, MENU_ORANGE if over or hl else Color(0.04, 0.04, 0.05, 0.9))
			ui.draw_rect(tr, lc, false, 1.0)
			_txt(Vector2(tr.position.x, tr.end.y - 2.5), lab, 7, Color(0.05, 0.04, 0.03) if over or hl else Color(0.92, 0.92, 0.92), HORIZONTAL_ALIGNMENT_CENTER, tw)
	# les boutons par-dessus
	for code in pos:
		if code == JOY_BUTTON_LEFT_STICK or code == JOY_BUTTON_RIGHT_STICK:
			_txt(Vector2(pos[code].x - 6, pos[code].y + 2.5), "L3" if code == JOY_BUTTON_LEFT_STICK else "R3", 6, Color(0.8, 0.8, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 12)
		else:
			_pad_glyph(pos[code], code, ps, 4.5)
		if _hit(Rect2(pos[code] - Vector2(6, 6), Vector2(12, 12)), "padbtn:%d" % code) and acts.has(code):
			pad_hl_next = code
		if pad_hl == code:
			ui.draw_arc(pos[code], 8, 0, TAU, 16, Color(1, 0.75, 0.3), 1.5)


## Écran de choix façon hangar : liste des mechas en boutons encadrés,
## fenêtre de prévisualisation sur fond noir, fiche technique dessous.
func _hangar_frame(p: int, size: Vector2) -> Rect2:
	if fighters() > 2:
		var cw := (size.x - 12.0) / fighters()
		return Rect2(6.0 + p * cw + 4.0, 44, cw - 8.0, 82)
	var fw := minf(128.0, size.x * 0.5 - 112.0)
	var fx := 104.0 if p == 0 else size.x - 104.0 - fw
	return Rect2(fx, 30, fw, 128)


func _hangar_list_x(p: int, size: Vector2) -> float:
	return 6.0 if p == 0 else size.x - 6.0 - 94.0


## Rayures diagonales dans un rectangle (fond de tôle striée).
func _stripes(r: Rect2, col: Color) -> void:
	ui.draw_rect(r, Color(0.07, 0.065, 0.075, 0.94))
	var step := 12.0
	var c := -r.size.y
	while c < r.size.x:
		var a := Vector2(r.position.x + maxf(c, 0.0), r.position.y + maxf(-c, 0.0))
		var lb := minf(r.size.x - maxf(c, 0.0), r.size.y - maxf(-c, 0.0))
		if lb > 0.0:
			ui.draw_line(a, a + Vector2(lb, lb), col, 3.0)
		c += step


func _bevel(r: Rect2, light: Color, dark: Color, w := 2.0) -> void:
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), light)
	ui.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), light)
	ui.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), dark)
	ui.draw_rect(Rect2(r.position + Vector2(r.size.x - w, 0), Vector2(w, r.size.y)), dark)


func _draw_select(size: Vector2) -> void:
	hangar_size = size
	if fighters() > 2:
		_draw_select_multi(size)
		return
	var f0 := _hangar_frame(0, size)
	var f1 := _hangar_frame(1, size)
	var sc := Color(0.13, 0.12, 0.14, 0.95)
	# fond strié partout sauf dans les deux fenêtres (la 3D s'y voit)
	_stripes(Rect2(0, 0, size.x, f0.position.y), sc)
	_stripes(Rect2(0, f0.end.y, size.x, size.y - f0.end.y), sc)
	_stripes(Rect2(0, f0.position.y, f0.position.x, f0.size.y), sc)
	_stripes(Rect2(f0.end.x, f0.position.y, f1.position.x - f0.end.x, f0.size.y), sc)
	_stripes(Rect2(f1.end.x, f0.position.y, size.x - f1.end.x, f0.size.y), sc)
	# titre
	_txt(Vector2(0, 21), "STAND DE TIR" if range_mode else "HANGAR", 20, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	ui.draw_rect(Rect2(size.x / 2 - 46, 25, 92, 2), Color(1, 0.45, 0.1))
	for p in 2:
		var s: Array = sel[p] if (p == 0 or versus) else ai_pick
		var cn: String = MechData.CLASSES[s[1]]
		var d: Dictionary = MechData.make(MechData.frame_of(cn), cn)
		var col: Color = P_COLORS[p]
		var human := p == 0 or versus
		var label := "J%d" % (p + 1) if human else "IA (%s)" % DIFF_NAMES[difficulty]
		if net_on:
			label = ("VOUS" if p == net_me else "ADVERSAIRE") + (" (HOTE)" if p == 0 else "")
			human = p == net_me
		var mine := (p == net_me) if net_on else (p == 0 or versus)
		# liste des mechas : boutons encadrés, sélection en orange
		var lx := _hangar_list_x(p, size)
		if not human and not net_on:
			_diff_button(Rect2(lx, 30, 94, 10), col)
		else:
			_txt(Vector2(lx, 38), label, 8, col)
		for ci in MechData.CLASSES.size():
			var cd: Dictionary = MechData.make(MechData.frame_of(MechData.CLASSES[ci]), MechData.CLASSES[ci])
			var r := Rect2(lx + (ci % 2) * 48.0, 42 + (ci / 2) * 14.0, 46, 12.5)
			var on: bool = ci == s[1]
			ui.draw_rect(r.grow(1), Color(0.35, 0.33, 0.36))
			ui.draw_rect(r, Color(1, 0.45, 0.08) if on else Color(0.02, 0.02, 0.03))
			_bevel(r, Color(1, 1, 1, 0.25), Color(0, 0, 0, 0.6), 1.0)
			var ai_slot := not human and not net_on
			if (mine and not ready_p[p]) or ai_slot:
				_hit(r, ("aipick:%d:%d" if ai_slot else "pick:%d:%d") % [p, ci])
				if r.has_point(mouse_v) and not on:
					ui.draw_rect(r, Color(1, 1, 1, 0.1))
			var tc := Color(0.05, 0.04, 0.03) if on else Color(0.92, 0.92, 0.92)
			_txt(Vector2(r.position.x + 3, r.position.y + 9.0), str(cd.class_title), 7, tc)
		# fenêtre de prévisualisation
		var fr := _hangar_frame(p, size)
		ui.draw_rect(fr.grow(3), Color(0.32, 0.3, 0.33), false, 3.0)
		_bevel(fr.grow(1), Color(0.6, 0.58, 0.6), Color(0.1, 0.1, 0.12), 1.0)
		_txt(Vector2(fr.position.x + 4, fr.position.y + 10), "%s  N.%s" % [d.class_title, _serial_txt(p, cn)], 8, d.glow)
		if mine and not ready_p[p]:
			_paint_row(p, fr)
		if ready_p[p]:
			ui.draw_rect(Rect2(fr.position.x, fr.end.y - 16, fr.size.x, 16), Color(0, 0, 0, 0.7))
			_txt(Vector2(fr.position.x, fr.end.y - 4), "PRET !", 12, Color(0.5, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, fr.size.x)
		# fiche technique sous la liste et la fenêtre
		var x := lx if p == 0 else fr.position.x
		var y := 166.0
		var ww := fr.end.x - lx if p == 0 else (lx + 94.0) - fr.position.x
		ui.draw_rect(Rect2(x, y - 4, ww, 58), Color(0, 0, 0, 0.6))
		ui.draw_rect(Rect2(x, y - 4, ww, 1), col)
		_txt(Vector2(x + 3, y + 6), str(d.style), 8, Color(0.92, 0.92, 0.95))
		var keys: Array = d.bars.keys()
		for bi in keys.size():
			var bx := x + 3 + (bi % 2) * (ww * 0.5)
			var byy := y + 10 + (bi / 2) * 9
			_txt(Vector2(bx, byy + 6), str(keys[bi]), 7, Color(0.75, 0.75, 0.8))
			for b in 5:
				ui.draw_rect(Rect2(bx + 42 + b * 11, byy + 1, 9, 5), col if b < d.bars[keys[bi]] else Color(0.25, 0.22, 0.28))
		if str(d.get("secondary_name", "")) != "":
			_txt(Vector2(x + 3, y + 39), "ARME 2", 6, Color(0.6, 0.6, 0.65))
			_txt(Vector2(x + 34, y + 39), str(d.secondary_name), 7, Color(1, 0.8, 0.5))
		_txt(Vector2(x + 3, y + 49), "SPECIALE", 6, Color(0.6, 0.6, 0.65))
		_txt(Vector2(x + 34, y + 49), str(d.special_name), 7, d.glow)
	_button(Rect2(size.x / 2 - 55, size.y - 36, 110, 16), "PRET !" if net_on else "COMBATTRE", "act:ok_all" if versus and not net_on else "act:ok", Color(0.6, 1, 0.4))
	if net_on:
		var nready := 0
		for k in fighters():
			if ready_p[k]:
				nready += 1
		var wait := "%d JOUEURS  -  PRETS : %d / %d" % [fighters(), nready, fighters()]
		if net.is_host and net.n_players < Net.MAX_PLAYERS:
			wait += "   (D'AUTRES PEUVENT ENCORE REJOINDRE)"
		_txt(Vector2(0, size.y - 40), wait, 8, Color(0.6, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_txt(Vector2(size.x - 80, 12), "PING %d ms" % int(net.rtt * 1000.0), 7, Color(0.7, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if net.transport == "steam" and net.is_host and net.n_players < Net.MAX_PLAYERS:
			_button(Rect2(size.x - 160, 22, 150, 13), "INVITER DES AMIS STEAM", "act:steam_invite", Color(0.5, 0.8, 1))
	_button(Rect2(6, 6, 56, 13), "RETOUR", "act:back")
	_fighter_count(size)



## Choix du nombre de mechas (2, 3 ou 4, chacun pour soi).
func _fighter_count(size: Vector2) -> void:
	_match_opts(size)
	if net_on:
		return
	var r := Rect2(size.x - 150, 6, 144, 13)
	ui.draw_rect(r.grow(1), Color(0.36, 0.34, 0.37))
	ui.draw_rect(r, Color(0.02, 0.02, 0.03, 0.92))
	var lab := "MECHAS : %d  (%s)" % [n_fighters, ["", "", "1 CONTRE 1", "1v1v1", "1v1v1v1", "1v1v1v1v1"][n_fighters]]
	_txt(Vector2(r.position.x, r.position.y + 10), lab, 8, Color(0.92, 0.92, 0.92), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for side in 2:
		var b := Rect2(r.position.x + 1 if side == 0 else r.end.x - 12, r.position.y + 1, 11, 11)
		var over := _hit(b, "act:nf_down" if side == 0 else "act:nf_up")
		ui.draw_rect(b, MENU_ORANGE if over else Color(0.2, 0.2, 0.22))
		_txt(Vector2(b.position.x, b.position.y + 9), "<" if side == 0 else ">", 9, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


## Choix de l'arène (en ligne : l'hôte choisit, les autres voient).
func _match_opts(size: Vector2) -> void:
	# l'arène se vote juste avant le combat (écran de vote)
	# objectif et durée : une ligne en bas à droite
	var can_set := not net_on or net.is_host
	var gy := size.y - 20 if fighters() != 4 else size.y - 35
	var labs := [["OBJECTIF : " + _goal_txt(), "act:goal"], ["TEMPS : " + _time_txt(), "act:time"]]
	for k in 2:
		var b := Rect2(size.x - 150 + k * 73, gy, 71, 13)
		var ov := can_set and _hit(b, labs[k][1])
		ui.draw_rect(b, MENU_ORANGE if ov else Color(0.02, 0.02, 0.03, 0.92))
		ui.draw_rect(b, Color(0.36, 0.34, 0.37), false, 1.0)
		_txt(Vector2(b.position.x, b.position.y + 9), labs[k][0], 6, Color(0.05, 0.04, 0.03) if ov else Color(1, 0.8, 0.45), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	if fighters() == 4:
		var tr := Rect2(size.x - 150, size.y - 20, 144, 13)
		var can := not net_on or net.is_host
		var over := can and _hit(tr, "act:teams")
		ui.draw_rect(tr, MENU_ORANGE if over else Color(0.02, 0.02, 0.03, 0.92))
		ui.draw_rect(tr, Color(0.36, 0.34, 0.37), false, 1.0)
		var lab := "MODE : 2 CONTRE 2  (J1+J3 / J2+J4)" if teams else "MODE : CHACUN POUR SOI"
		_txt(Vector2(tr.position.x, tr.position.y + 9), lab, 7, Color(0.05, 0.04, 0.03) if over else (Color(0.4, 0.8, 1.0) if teams else Color(0.9, 0.9, 0.9)), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)


## Hangar à 3 ou 4 mechas : une colonne par place (fenêtre, liste, armes).
func _draw_select_multi(size: Vector2) -> void:
	var nf := fighters()
	var sc := Color(0.13, 0.12, 0.14, 0.95)
	var f0 := _hangar_frame(0, size)
	_stripes(Rect2(0, 0, size.x, f0.position.y), sc)
	_stripes(Rect2(0, f0.end.y, size.x, size.y - f0.end.y), sc)
	var xl := 0.0
	for p in nf:
		var fr := _hangar_frame(p, size)
		_stripes(Rect2(xl, f0.position.y, fr.position.x - xl, f0.size.y), sc)
		xl = fr.end.x
	_stripes(Rect2(xl, f0.position.y, size.x - xl, f0.size.y), sc)
	_txt(Vector2(0, 21), "STAND DE TIR" if range_mode else "HANGAR", 20, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	ui.draw_rect(Rect2(size.x / 2 - 46, 25, 92, 2), MENU_ORANGE)
	var pads := Input.get_connected_joypads().size()
	for p in nf:
		var fr := _hangar_frame(p, size)
		var col: Color = P_COLORS[p]
		var human := _is_human(p)
		var ci_sel := _pick_of(p)
		var cn: String = MechData.CLASSES[ci_sel]
		var d: Dictionary = MechData.make(MechData.frame_of(cn), cn)
		var label := "J%d" % (p + 1) if human else "IA %d (%s)" % [p, DIFF_NAMES[difficulty]]
		if human and not net_on and not tuto:
			# commande de ce joueur : clic pour choisir clavier, clavier droit ou une manette
			var dv := _eff_dev(p)
			var dr := Rect2(fr.position.x, 31, minf(fr.size.x, 120), 10)
			var over := _hit(dr, "dev:%d" % p)
			ui.draw_rect(dr, Color(1, 1, 1, 0.15) if over else Color(0.03, 0.03, 0.04, 0.9))
			ui.draw_rect(dr, col, false, 1.0)
			var dn := _dev_name(dv) if dv != -1 or p < 2 else "MANETTE ?"
			_txt(Vector2(dr.position.x + 3, dr.position.y + 7.5), "%s : %s  >" % [label, dn], 6.5 if dr.size.x < 110 else 7, col if dv != -1 else Color(1, 0.35, 0.25))
		elif human:
			_txt(Vector2(fr.position.x, 39), label, 7, col)
		else:
			_diff_button(Rect2(fr.position.x, 31, minf(fr.size.x, 96), 10), col, "IA %d" % p)
		ui.draw_rect(fr.grow(2), Color(0.32, 0.3, 0.33), false, 2.0)
		_txt(Vector2(fr.position.x + 3, fr.position.y + 9), "%s  N.%s" % [d.class_title, _serial_txt(p, cn)], 7, d.glow)
		if human and (not net_on or p == net_me) and not ready_p[p]:
			_paint_row(p, fr)
		if human and ready_p[p]:
			ui.draw_rect(Rect2(fr.position.x, fr.end.y - 13, fr.size.x, 13), Color(0, 0, 0, 0.7))
			_txt(Vector2(fr.position.x, fr.end.y - 3), "PRET !", 10, Color(0.5, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, fr.size.x)
		# liste compacte des 7 mechas
		for ci in MechData.CLASSES.size():
			var cd: Dictionary = MechData.make(MechData.frame_of(MechData.CLASSES[ci]), MechData.CLASSES[ci])
			var cw2 := fr.size.x * 0.5
			var r := Rect2(fr.position.x + (ci % 2) * cw2, fr.end.y + 6 + (ci / 2) * 10.0, cw2 - 1, 9)
			var on: bool = ci == ci_sel
			ui.draw_rect(r, MENU_ORANGE if on else Color(0.02, 0.02, 0.03, 0.9))
			if (human and not ready_p[p]) or not human:
				_hit(r, ("pick:%d:%d" if human else "aipick:%d:%d") % [p, ci])
				if r.has_point(mouse_v) and not on:
					ui.draw_rect(r, Color(1, 1, 1, 0.12))
			var tc := Color(0.05, 0.04, 0.03) if on else Color(0.92, 0.92, 0.92)
			_txt(Vector2(r.position.x + 2, r.position.y + 7), str(cd.class_title), 6, tc)
		var y := fr.end.y + 6 + 8 * 10.0 + 6
		# stats compactes : blindage, vitesse, mêlée, tir (5 crans chacune)
		var keys: Array = d.bars.keys()
		var half_w := fr.size.x * 0.5
		var sq := clampf((half_w - 18.0) / 5.0, 3.0, 8.0)
		for bi in keys.size():
			var bx := fr.position.x + (bi % 2) * half_w
			var byy := y + (bi / 2) * 7.0
			_txt(Vector2(bx, byy + 5), str(keys[bi]).substr(0, 3), 5, Color(0.75, 0.75, 0.8))
			for b in 5:
				ui.draw_rect(Rect2(bx + 15 + b * sq, byy, sq - 1, 4), col if b < int(d.bars[keys[bi]]) else Color(0.25, 0.22, 0.28))
		y += 20
		var maxc := int(fr.size.x / 3.6)
		var arms_t := str(d.arms)
		if arms_t.length() > maxc:
			arms_t = arms_t.substr(0, maxc - 2) + ".."
		_txt(Vector2(fr.position.x, y), arms_t, 6, Color(1, 0.8, 0.5))
		_txt(Vector2(fr.position.x, y + 8), "SPE : " + str(d.special_name), 6, d.glow)
	_button(Rect2(size.x / 2 - 55, size.y - 20, 110, 15), "COMBATTRE", "act:ok_all" if versus else "act:ok", Color(0.6, 1, 0.4))
	_button(Rect2(6, 6, 56, 13), "RETOUR", "act:back")
	_fighter_count(size)


## Bouton « IA : NORMALE » du hangar : un clic change le niveau de toutes les IA.
func _diff_button(r: Rect2, col: Color, who := "IA") -> void:
	var over := _hit(r, "diff")
	ui.draw_rect(r, Color(1, 1, 1, 0.15) if over else Color(0.03, 0.03, 0.04, 0.9))
	ui.draw_rect(r, col, false, 1.0)
	_txt(Vector2(r.position.x + 3, r.position.y + 7.5), "%s : %s  >" % [who, DIFF_NAMES[difficulty]], 6.5 if r.size.x < 96 else 7, col)


## Place les mechas du hangar dans leurs fenêtres et les fait tourner.
func _hangar_cam(cam: Camera3D, delta: float) -> void:
	cam.global_position = Vector3(0, 44.0, 14.0)
	cam.look_at(Vector3(0, 43.0, 0))
	cam.fov = 50.0
	if hangar_bg == null:
		hangar_bg = Node3D.new()
		world.add_child(hangar_bg)
		var wall := PS1.material(Color(0.06, 0.06, 0.07), "joint")
		PS1.part(hangar_bg, "box", Vector3(40, 20, 0.5), Vector3(0, 44, -6), wall)
		# plateaux tournants sous les mechas
		for x in 5:
			var disc := PS1.part(hangar_bg, "cyl", Vector3(1.8, 0.2, 0), Vector3.ZERO, PS1.material(Color(0.3, 0.29, 0.31), "plate"))
			PS1.part(disc, "box", Vector3(3.0, 0.22, 0.12), Vector3.ZERO, PS1.material(Color(1.0, 0.6, 0.15), "hazard", 0.6))
			hangar_discs.append(disc)
	hangar_bg.visible = true
	if mechs.size() < 2 or hangar_size == Vector2.ZERO:
		return
	hangar_spin += delta * 0.6
	for dd in hangar_discs.size():
		hangar_discs[dd].visible = dd < mechs.size()
	var multi := mechs.size() > 2
	for p in mechs.size():
		var fr := _hangar_frame(p, hangar_size)
		var vp := (fr.get_center() + Vector2(0, 6)) * k / SHRINK
		var at := cam.project_position(vp, 19.0 if multi else 14.0)
		var m := mechs[p]
		m.global_position = at - Vector3.UP * (2.6 if multi else 2.3)
		if p < hangar_discs.size():
			hangar_discs[p].global_position = m.global_position - Vector3.UP * 0.1
			hangar_discs[p].rotation.y = -hangar_spin
		m.velocity = Vector3.ZERO
		var a := hangar_spin + (PI * 0.25 if p == 0 else -PI * 0.25)
		m.look_dir = Vector3(sin(a), 0, cos(a))


const PART_COLOR_OK := Color(0.35, 0.9, 0.35)


## Schéma du mecha : chaque pièce change de couleur selon son état.
func _draw_parts(m: Mech, o: Vector2, s: float, title: String, col: Color) -> void:
	_txt(o + Vector2(0, -3), title, 8, col)
	var rects := {
		"head": Rect2(4, 0, 4, 3), "arm_l": Rect2(0, 4, 2.5, 6), "arm_r": Rect2(9.5, 4, 2.5, 6),
		"torso": Rect2(3, 4, 6, 6), "reactor": Rect2(13, 5, 3, 4),
		"leg_l": Rect2(3, 11, 2.5, 6), "leg_r": Rect2(6.5, 11, 2.5, 6),
	}
	for p in rects:
		var r: Rect2 = rects[p]
		var rr := Rect2(o + r.position * s + Vector2(0, 2), r.size * s)
		var c := Color(0.12, 0.1, 0.12)
		if m.lost.has(p):
			ui.draw_rect(rr, Color(0.1, 0.05, 0.05, 0.8))
			ui.draw_line(rr.position, rr.end, Color(0.9, 0.15, 0.1), 1.0)
			ui.draw_line(Vector2(rr.position.x, rr.end.y), Vector2(rr.end.x, rr.position.y), Color(0.9, 0.15, 0.1), 1.0)
			continue
		var full: float = m.max_hp * MechData.PARTS[p][0]
		var kk := clampf(m.part_hp[p] / full, 0.0, 1.0)
		c = Color(0.95, 0.2, 0.1).lerp(Color(1, 0.85, 0.2), clampf(kk * 2.0, 0, 1)).lerp(PART_COLOR_OK, clampf(kk * 2.0 - 1.0, 0, 1))
		ui.draw_rect(rr.grow(1), Color(0, 0, 0, 0.8))
		ui.draw_rect(rr, c)


func _draw_hud(size: Vector2) -> void:
	if mechs.size() < 2:
		return
	var n := views.size()
	var full := size
	var real_k := k
	for vi in n:
		# chaque vue est dessinée dans son propre repère (réduit en grille 2 x 2)
		var vr := _view_rect(vi, full)
		var hs := 0.62 if n > 2 else 1.0
		k = real_k * hs
		hud_px = vr.position * real_k
		size = vr.size / hs
		ui.draw_set_transform(hud_px, 0.0, Vector2(k, k))
		var w := size.x
		var v = views[vi]
		var i: int = v.follow
		var m := mechs[i]
		var e := m.target
		var x0 := 0.0
		var col: Color = P_COLORS[i]
		var cam: Camera3D = v.cam
		# Lignes de vitesse sur les bords de l'écran
		var vsp: float = v.get("speed", 0.0)
		var fast_k := clampf((vsp - 14.0) / 22.0, 0.0, 1.0)
		if m.state in ["dash", "dashstrike", "ram"]:
			fast_k = maxf(fast_k, 0.8)
		if fast_k > 0.0 and not m.dead:
			var c := Vector2(x0 + w * 0.5, size.y * 0.5)
			var lc := Color(1, 1, 1, 0.22 * fast_k)
			for li in int(5 + 11 * fast_k):
				var ang := randf() * TAU
				var dirv := Vector2(cos(ang), sin(ang))
				var r0 := randf_range(0.42, 0.55) * maxf(w, size.y)
				var r1 := r0 + randf_range(20.0, 60.0) * fast_k
				ui.draw_line(c + dirv * r0, c + dirv * r1, lc, randf_range(1.0, 2.0))
		# 2 contre 2 : chevron au-dessus de chaque mecha (bleu = allié, rouge = ennemi)
		if team_mode():
			for om in mechs:
				if om == m or om.dead or cam.is_position_behind(om.global_position + Vector3.UP * 4.2):
					continue
				var tp := cam.unproject_position(om.global_position + Vector3.UP * 4.2) * SHRINK / k + Vector2(x0, 0)
				if tp.x < x0 or tp.x > x0 + w:
					continue
				var ally: bool = om.team == m.team
				var tc := Color(0.3, 0.75, 1.0) if ally else Color(1.0, 0.25, 0.2)
				ui.draw_colored_polygon(PackedVector2Array([tp + Vector2(-4, -5), tp + Vector2(4, -5), tp + Vector2(0, 1)]), tc)
				if ally:
					_txt(tp + Vector2(-20, -7), "ALLIE", 6, tc, HORIZONTAL_ALIGNMENT_CENTER, 40)
		# Nom des capacités utilisées, au-dessus de chaque mecha
		for om in mechs:
			if false and om.callout_t > 0.0 and not cam.is_position_behind(om.global_position + Vector3.UP * 4.5):
				var sp2 := cam.unproject_position(om.global_position + Vector3.UP * 4.5) * SHRINK / k + Vector2(x0, 0)
				if sp2.x > x0 and sp2.x < x0 + w:
					var ca := clampf(om.callout_t * 3.0, 0.0, 1.0)
					var cc: Color = om.data.glow
					cc.a = ca
					var rise := (1.3 - om.callout_t) * 6.0
					ui.draw_rect(Rect2(sp2.x - 50, sp2.y - 9 - rise, 100, 12), Color(0, 0, 0, 0.55 * ca))
					_txt(Vector2(sp2.x - 50, sp2.y - rise), om.callout, 8, cc, HORIZONTAL_ALIGNMENT_CENTER, 100)
		# Voile rouge quand on encaisse
		if v.hurt > 0.0:
			ui.draw_rect(Rect2(x0, 0, w, size.y), Color(0.8, 0.05, 0.0, v.hurt * 0.3))
			var bw: float = 10.0 * v.hurt
			ui.draw_rect(Rect2(x0, 0, bw, size.y), Color(1, 0.1, 0, v.hurt * 0.5))
			ui.draw_rect(Rect2(x0 + w - bw, 0, bw, size.y), Color(1, 0.1, 0, v.hurt * 0.5))
		# Radar perturbé (tête arrachée ou brouillage) : neige et lignes parasites
		if m.radar_down() and not m.dead:
			var strength := 1.0 if m.jam_t > 0.0 else 0.45
			for kk in int(40 * strength):
				var yy := randf() * size.y
				ui.draw_rect(Rect2(x0 + randf() * w, yy, randf_range(4, 40), 1), Color(1, 1, 1, randf_range(0.05, 0.3) * strength))
			if randf() < 0.15 * strength:
				ui.draw_rect(Rect2(x0, randf() * size.y, w, randf_range(2, 10)), Color(0.6, 0.9, 1, 0.15))
		_cockpit(m, e, v, cam, x0, w, size, vi, n, i)
		# Statut ou dernier démembrement
		var st := ""
		var ev: Array = events[i]
		if ev[1] > 0.0:
			st = ev[0]
		elif m.overheat > 0.0:
			st = "SURCHAUFFE !"
		elif m.held_by:
			st = "PROJETE !"
		elif m.stun_t > 0.0 and m.hard_stun:
			st = "SONNE ! (OUVERT)"
		elif m.stun_t > 0.0:
			st = "SONNE : PARE POUR T'EN SORTIR !"
		elif m.frenzy_t > 0.0:
			st = "FRENESIE !"
		elif m.jam_t > 0.5:
			st = "SYSTEMES BROUILLES"
		elif m.id == "therm" and m.heat >= 60.0:
			st = "CHALEUR : DEGATS +30%"
		elif m.poison > 0.0:
			st = "EMPOISONNE"
		elif m.burn > 0.0:
			st = "EN FEU"
		if st != "":
			var blink := Color(1, 0.5, 0.2) if int(mode_t * 6) % 2 == 0 else Color(1, 1, 0.5)
			var lines := st.split("\n")
			for li in lines.size():
				_txt(Vector2(x0, size.y - 52 + li * 11), lines[li], 10, blink, HORIZONTAL_ALIGNMENT_CENTER, w)
		if m.dead and n > 1:
			_txt(Vector2(0, size.y * 0.42), "DETRUIT", 18, Color(1, 0.3, 0.2), HORIZONTAL_ALIGNMENT_CENTER, w)
	k = real_k
	hud_px = Vector2.ZERO
	size = full
	ui.draw_set_transform(hud_px, 0.0, Vector2(k, k))
	if n > 1:
		ui.draw_rect(Rect2(size.x / 2 - 1, 0, 2, size.y), Color(0, 0, 0))
	if n > 2:
		ui.draw_rect(Rect2(0, size.y / 2 - 1, size.x, 2), Color(0, 0, 0))
	if n == 3:
		# 4e case : vue d'ensemble des scores
		var r4 := Rect2(size.x / 2 + 1, size.y / 2 + 1, size.x / 2 - 1, size.y / 2 - 1)
		_stripes(r4, Color(0.1, 0.1, 0.11, 1.0))
		_txt(Vector2(r4.position.x, r4.position.y + 30), "DEADFRAME", 20, Color(0.9, 0.85, 0.75), HORIZONTAL_ALIGNMENT_CENTER, r4.size.x)
		for p in mechs.size():
			var tx := "%s  %d" % [_pname(p), wins[p]] + ("  X" if mechs[p].dead else "")
			_txt(Vector2(r4.position.x, r4.position.y + 52 + p * 14), tx, 9, P_COLORS[p], HORIZONTAL_ALIGNMENT_CENTER, r4.size.x)
	# Chrono
	# (plus de chrono : pas de limite de temps)
	if net_on:
		_txt(Vector2(size.x / 2 - 40, 30), "PING %d ms  DELAI %d" % [int(net.rtt * 1000.0), net_delay], 7, Color(0.7, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if stall_t > 0.25:
			_txt(Vector2(0, size.y * 0.3), "ATTENTE DE L'ADVERSAIRE...", 12, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if quit_ask > 0.0:
			_txt(Vector2(0, size.y * 0.3 + 14), "ECHAP ENCORE POUR ABANDONNER", 10, Color(1, 0.5, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.desync_tick >= 0:
			_txt(Vector2(0, 40), "DESYNCHRONISATION DETECTEE (image %d)" % net.desync_tick, 8, Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x)


const MENU_ORANGE := Color(1.0, 0.45, 0.08)
const HUD_COLS := [Color(1.0, 0.58, 0.18), Color(0.35, 0.85, 1.0), Color(0.4, 1.0, 0.45), Color(1.0, 0.5, 0.85), Color(1.0, 0.92, 0.3)]


## HUD cockpit monochrome (phosphore ambre pour J1, vert pour J2) :
## compteur de vitesse, jauge d'énergie verticale, bande de cap, cadre de visée,
## radar, panneau d'armes, schéma du châssis, alerte de dégâts.
const HUD_SCALE := 0.78


## Réduit ce qui suit autour d'un point d'ancrage (coin de l'écran), dans le
## repère courant du HUD (décalage hud_px, échelle k).
var grp_o := Vector2.ZERO # groupe réduit en cours : point d'ancrage
var grp_s := 1.0 # et échelle (1 = aucun)


func _hud_scale(anchor: Vector2, sc: float) -> void:
	grp_o = anchor
	grp_s = sc
	ui.draw_set_transform(hud_px + anchor * k * (1.0 - sc), 0.0, Vector2(k * sc, k * sc))


func _hud_reset() -> void:
	grp_o = Vector2.ZERO
	grp_s = 1.0
	ui.draw_set_transform(hud_px, 0.0, Vector2(k, k))


## Plaque de blindage du HUD : coins coupés, fond sombre translucide,
## liseré, reflet en haut, rivets et lignes de balayage.
func _plate(r: Rect2, hc: Color, cut := 6.0, accent := true) -> void:
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), Vector2(b.x, b.y - cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	ui.draw_colored_polygon(pts, Color(0.02, 0.025, 0.035, 0.74))
	var yy := a.y + 2.0
	while yy < b.y - 1.0:
		ui.draw_line(Vector2(a.x + 2, yy), Vector2(b.x - 2, yy), Color(hc.r, hc.g, hc.b, 0.045), 1.0)
		yy += 3.0
	var ol := pts.duplicate()
	ol.append(pts[0])
	ui.draw_polyline(ol, Color(hc.r, hc.g, hc.b, 0.55), 1.0)
	ui.draw_line(a + Vector2(cut + 1, 1.5), Vector2(b.x - 1, a.y + 1.5), Color(1, 1, 1, 0.12), 1.0)
	if accent:
		ui.draw_rect(Rect2(a.x + 1, a.y + cut + 1, 2, r.size.y - cut - 3), hc)
	for rv in [Vector2(b.x - 4, a.y + 3), Vector2(a.x + 4, b.y - 4)]:
		ui.draw_rect(Rect2(rv, Vector2(2, 2)), Color(hc.r, hc.g, hc.b, 0.7))


## Schéma du châssis dans une plaque : chaque pièce passe de la couleur du
## HUD au jaune puis au rouge selon ses dégâts, clignote quand elle va
## lâcher, et est barrée quand elle est arrachée. Blindage total en %.
func _chassis(m: Mech, r: Rect2, hc: Color, red: Color, blink: bool) -> void:
	_plate(r, hc, 6.0)
	_txt(r.position + Vector2(7, 9), "CHASSIS", 6, Color(hc.r, hc.g, hc.b, 0.6))
	# vie réelle : le mecha meurt quand son blindage OU son torse tombe à zéro
	var torso_full: float = m.max_hp * MechData.PARTS["torso"][0]
	var torso_k := 0.0 if m.lost.has("torso") else clampf(m.part_hp["torso"] / torso_full, 0.0, 1.0)
	var tot := minf(clampf(m.hp / m.max_hp, 0.0, 1.0), torso_k)
	var tc := hc if tot > 0.5 else (Color(1, 0.85, 0.2) if tot > 0.25 else red)
	_txt(r.position + Vector2(7, 9), "%d %%" % int(tot * 100.0), 7, tc, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12)
	var o := r.position + Vector2(r.size.x * 0.5 - 13, 13)
	var s := 2.2
	# silhouette : tête, épaules/bras, torse, réacteur au dos, jambes
	var shapes := {
		"head": Rect2(4.5, 0, 3, 3), "torso": Rect2(3, 3.5, 6, 6.5),
		"arm_l": Rect2(0, 3.5, 2.5, 7), "arm_r": Rect2(9.5, 3.5, 2.5, 7),
		"reactor": Rect2(4.5, 10.3, 3, 1.6),
		"leg_l": Rect2(3, 12.3, 2.5, 6.5), "leg_r": Rect2(6.5, 12.3, 2.5, 6.5),
	}
	for p in shapes:
		var sr: Rect2 = shapes[p]
		var rr := Rect2(o + sr.position * s, sr.size * s)
		if m.lost.has(p):
			ui.draw_rect(rr, Color(0.12, 0.03, 0.03, 0.85))
			ui.draw_rect(rr, Color(red.r, red.g, red.b, 0.6), false, 1.0)
			ui.draw_line(rr.position, rr.end, red, 1.0)
			ui.draw_line(Vector2(rr.position.x, rr.end.y), Vector2(rr.end.x, rr.position.y), red, 1.0)
			continue
		var full: float = m.max_hp * MechData.PARTS[p][0]
		var kk := clampf(m.part_hp[p] / full, 0.0, 1.0)
		var c := red.lerp(Color(1, 0.85, 0.2), clampf(kk * 2.0, 0, 1)).lerp(hc, clampf(kk * 2.0 - 1.0, 0, 1))
		if kk < 0.25 and not blink:
			c = Color(c.r, c.g, c.b, 0.35)
		ui.draw_rect(rr, Color(c.r, c.g, c.b, 0.25))
		# remplissage vertical selon la vie restante de la pièce
		ui.draw_rect(Rect2(rr.position.x, rr.end.y - rr.size.y * kk, rr.size.x, rr.size.y * kk), c)
		ui.draw_rect(rr, Color(0, 0, 0, 0.7), false, 1.0)


## Jauge segmentée en parallélogrammes (style instrument de bord).
func _seg_bar(r: Rect2, frac: float, col: Color, segs := 10) -> void:
	var sw := r.size.x / segs
	for si in segs:
		var x := r.position.x + si * sw
		var on := si < roundi(frac * segs)
		var c := col if on else Color(col.r, col.g, col.b, 0.16)
		var sk := r.size.y * 0.6
		ui.draw_colored_polygon(PackedVector2Array([Vector2(x + sk, r.position.y), Vector2(x + sw - 1, r.position.y), Vector2(x + sw - 1 - sk, r.end.y), Vector2(x, r.end.y)]), c)


func _cockpit(m: Mech, e: Mech, v: Dictionary, cam: Camera3D, x0: float, w: float, size: Vector2, vi: int, n: int, i: int) -> void:
	var hc: Color = HUD_COLS[i]
	var dim := Color(hc.r, hc.g, hc.b, 0.4)
	var red := Color(1, 0.22, 0.15)
	var blink := int(mode_t * 6) % 2 == 0
	var H := size.y
	var cx := x0 + w * 0.5
	var cy := H * 0.5
	var sh := Color(0, 0, 0, 0.55)
	# --- alerte : un ennemi tout proche arme un coup (losange rouge au-dessus du
	# réticule, qui devient blanc quand c'est le moment de parer)
	var warn := -1.0
	for om: Mech in mechs:
		if om == m or om.dead or om.team == m.team and team_mode() or om.cloak_t > 0.0:
			continue
		if om.global_position.distance_to(m.global_position) > 10.0:
			continue
		var tl := om.time_to_hit()
		if tl >= 0.0 and (warn < 0.0 or tl < warn):
			warn = tl
	if warn >= 0.0:
		var now := warn <= 0.12
		var wc := Color(1, 1, 1) if now else Color(1, 0.2, 0.1)
		var wp := Vector2(x0 + w * 0.5, H * 0.5 - 26.0)
		var r2 := 6.0 + (3.0 if now else clampf(1.0 - warn / 0.5, 0.0, 1.0) * 3.0)
		var dia := PackedVector2Array([wp + Vector2(0, -r2), wp + Vector2(r2, 0), wp + Vector2(0, r2), wp + Vector2(-r2, 0), wp + Vector2(0, -r2)])
		ui.draw_colored_polygon(dia, Color(0, 0, 0, 0.6))
		ui.draw_polyline(dia, wc, 1.5)
		ui.draw_rect(Rect2(wp + Vector2(-0.75, -r2 * 0.5), Vector2(1.5, r2 * 0.55)), wc)
		ui.draw_rect(Rect2(wp + Vector2(-0.75, r2 * 0.25), Vector2(1.5, 1.5)), wc)
		if now:
			ui.draw_arc(wp, r2 + 4.0, 0, TAU, 16, Color(1, 1, 1, 0.6), 1.0)
	# --- zone de visée (invisible, sert à placer la flèche hors écran)
	var fw := minf(w * 0.4, 180.0)
	var fh := H * 0.36
	# --- ennemi : crochets de cible, verrouillage, distance, flèche hors écran
	if is_instance_valid(e) and not e.dead and not m.radar_down() and e.cloak_t <= 0.0:
		var dist := m.global_position.distance_to(e.global_position)
		var behind := cam.is_position_behind(e.hurt_center())
		var sp := cam.unproject_position(e.hurt_center()) * SHRINK / k + Vector2(x0, 0)
		if not behind and sp.x > x0 and sp.x < x0 + w and sp.y > 0 and sp.y < H:
			var bs := clampf(260.0 / maxf(dist, 3.0), 7.0, 40.0)
			var bc := red if m.locked else hc
			for cn in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var q: Vector2 = sp + cn * bs
				ui.draw_line(q, q - Vector2(cn.x * bs * 0.45, 0), bc, 1.0)
				ui.draw_line(q, q - Vector2(0, cn.y * bs * 0.45), bc, 1.0)
			_txt(Vector2(sp.x + bs + 3, sp.y + bs), "%d" % int(dist), 7, bc)
			if m.locked:
				_txt(Vector2(sp.x - 20, sp.y - bs - 3), "LOCK", 7, red if blink else hc, HORIZONTAL_ALIGNMENT_CENTER, 40)
		else:
			# flèche au bord du cadre vers l'ennemi
			var to := e.global_position - m.global_position
			var ang := atan2(to.x, to.z) - m.aim_yaw
			var dv := Vector2(-sin(ang), -cos(ang))
			var ap := Vector2(cx, cy) + dv * Vector2(fw * 0.5 + 8, fh * 0.5 + 8)
			var perp := Vector2(-dv.y, dv.x)
			ui.draw_colored_polygon(PackedVector2Array([ap + dv * 6, ap - dv * 3 + perp * 4, ap - dv * 3 - perp * 4]), hc)
	# --- viseur central
	var c := Vector2(cx, cy)
	var on := m.aim_on_target()
	var rc := red if on else hc
	var gap: float = 4.0 + v.kick * 6.0 + (2.0 if m.radar_down() else 0.0)
	if m.radar_down():
		c += Vector2(randf_range(-2, 2), randf_range(-2, 2))
	for dv2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		ui.draw_line(c + dv2 * gap, c + dv2 * (gap + 6.0), sh, 3.0)
		ui.draw_line(c + dv2 * gap, c + dv2 * (gap + 6.0), rc, 1.0)
	ui.draw_rect(Rect2(c - Vector2(0.5, 0.5), Vector2(1, 1)), rc)
	if on:
		ui.draw_arc(c, gap + 8.0, PI * 1.1, PI * 1.9, 8, rc, 1.0)
		ui.draw_arc(c, gap + 8.0, PI * 0.1, PI * 0.9, 8, rc, 1.0)
	if m.locked:
		_txt(Vector2(cx - 40, cy + 22), "VERROU %.1f" % maxf(m.lock_t, 0.0), 7, red, HORIZONTAL_ALIGNMENT_CENTER, 80)
	elif m.lock_cd > 0.0:
		_txt(Vector2(cx - 40, cy + 22), "VERROU %d s" % ceili(m.lock_cd), 7, dim, HORIZONTAL_ALIGNMENT_CENTER, 80)
	if m.state == "heavy" and m.heavy_charging:
		var cc: Color = Color(1, 1, 1) if m.heavy_charge >= 1.0 and blink else hc
		_txt(Vector2(cx - 40, cy + 32), "CHARGE", 7, cc, HORIZONTAL_ALIGNMENT_CENTER, 80)
		_bar(Rect2(cx - 20, cy + 35, 40, 3), m.heavy_charge, m.heavy_charge, cc)
	# HUD plus compact : chaque bloc est réduit autour de son coin d'écran
	_hud_scale(Vector2(x0, 0), HUD_SCALE)
	# --- compteur de vitesse (gros chiffres) + identité
	var kmh := int(Vector3(m.velocity.x, 0, m.velocity.z).length() * 3.6)
	var lx := x0 + 16.0
	_plate(Rect2(lx - 7, 8, 122, 34), hc, 7.0)
	_seg_bar(Rect2(lx, 32, 48, 4), clampf(kmh / 160.0, 0.0, 1.0), hc, 8)
	_txt(Vector2(lx, 26), "%03d" % kmh, 24, hc)
	_txt(Vector2(lx + 54, 15), "KM/H", 7, dim)
	var who := "J%d" % (i + 1) if (versus or i == 0) else "IA"
	if net_on:
		who = "VOUS" if i == net_me else "ADV."
	if versus and not net_on and m.input is PlayerInput and (m.input as PlayerInput).pad >= 0:
		who += " MANETTE %d" % (Input.get_connected_joypads().find((m.input as PlayerInput).pad) + 1)
	_txt(Vector2(lx + 54, 25), "%s %s" % [who, m.data.name], 7, hc)
	if range_mode or tuto:
		pass
	elif kill_mode():
		_txt(Vector2(lx + 54, 33), "KILLS %d / %d" % [wins[i], wins_needed()], 7, hc)
	else:
		for kk in wins_needed():
			ui.draw_rect(Rect2(lx + 54 + kk * 8, 28, 6, 4), hc if wins[i] > kk else Color(hc.r, hc.g, hc.b, 0.2))
	_hud_reset()
	_hud_scale(Vector2(x0, H), HUD_SCALE)
	# --- chaleur : barre horizontale segmentée en bas à gauche (se remplit en chauffant)
	var bw := minf(w * 0.3, 130.0)
	var gx := x0 + 14.0
	var gy := H - 22.0
	var hot: float = clampf(m.heat / 100.0, 0.0, 1.0)
	var ec := Color(1.0, lerpf(0.85, 0.25, hot), lerpf(0.4, 0.05, hot))
	if m.overheat > 0.0:
		ec = red if blink else Color(0.5, 0.1, 0.05)
	_plate(Rect2(gx - 7, gy - 13, bw + 14, 25), hc, 6.0)
	_txt(Vector2(gx, gy - 4), "SURCHAUFFE" if m.overheat > 0.0 else "CHALEUR", 7, ec)
	_txt(Vector2(gx, gy - 4), "%d %%" % int(hot * 100.0), 7, ec, HORIZONTAL_ALIGNMENT_RIGHT, bw)
	# bandes de danger au bout de la jauge
	for hz in 3:
		var hx := gx + bw - 12 + hz * 4
		ui.draw_line(Vector2(hx, gy + 9), Vector2(hx + 3, gy + 6), Color(1, 0.75, 0.1, 0.7), 1.0)
	_seg_bar(Rect2(gx, gy, bw, 6), hot, ec, 20)
	# repère : au-delà, un dash fait surchauffer
	var dx := gx + bw * (1.0 - m.dash_cost() / 100.0)
	ui.draw_line(Vector2(dx, gy - 3), Vector2(dx, gy + 8), Color(1, 1, 1, 0.6), 1.0)
	# --- état du châssis : schéma de MON mecha au-dessus de la chaleur
	_chassis(m, Rect2(gx - 7, gy - 72, 74, 56), hc, red, blink)
	_hud_reset()
	var pc := hc if m.parry_cd <= 0.0 else dim
	if m.state == "parry":
		pc = Color(1, 1, 0.5)
	if m.riposte_t > 0.0:
		_txt(Vector2(cx - 40, cy + 42), "RIPOSTE !", 9, Color(1, 0.9, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 80)
	# --- cadre fin autour de la vue, avec encoches aux coins
	var fr2 := Rect2(x0 + 5, 4, w - 10, H - 8)
	ui.draw_rect(fr2, Color(hc.r, hc.g, hc.b, 0.35), false, 1.0)
	for cn in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p0: Vector2 = fr2.position + fr2.size * cn
		var sx := 1.0 if cn.x == 0 else -1.0
		var sy := 1.0 if cn.y == 0 else -1.0
		# équerre épaisse à coin coupé
		var br := PackedVector2Array([p0 + Vector2(0, 22 * sy), p0 + Vector2(0, 6 * sy), p0 + Vector2(6 * sx, 0), p0 + Vector2(30 * sx, 0), p0 + Vector2(30 * sx, 3 * sy), p0 + Vector2(7 * sx, 3 * sy), p0 + Vector2(3 * sx, 7 * sy), p0 + Vector2(3 * sx, 22 * sy)])
		ui.draw_colored_polygon(br, hc)
		ui.draw_rect(Rect2(p0 + Vector2(34 * sx - (6 if sx < 0 else 0), 0 if sy > 0 else -2), Vector2(6, 2)), Color(hc.r, hc.g, hc.b, 0.6))
	# graduations sur les bords gauche et droit
	for kk in 9:
		var gy2 := H * 0.3 + kk * H * 0.05
		var gl := 6.0 if kk % 4 == 0 else 3.0
		ui.draw_line(Vector2(fr2.position.x, gy2), Vector2(fr2.position.x + gl, gy2), Color(hc.r, hc.g, hc.b, 0.5), 1.0)
		ui.draw_line(Vector2(fr2.end.x, gy2), Vector2(fr2.end.x - gl, gy2), Color(hc.r, hc.g, hc.b, 0.5), 1.0)
	_hud_scale(Vector2(x0 + w, 0), HUD_SCALE)
	# --- colonne des capacités à droite, de haut en bas, dans le cadre
	var cw2 := 92.0
	var px := x0 + w - cw2 - 12.0
	var py := 26.0
	# plaques de la colonne (arme, arme 2, spéciale, défense)
	var has2: bool = m.held_part != "" or str(m.data.get("secondary_name", "")) != ""
	_plate(Rect2(px - 8, py - 9, cw2 + 14, 42), hc, 7.0)
	var pyy := py + 36.0
	if has2:
		_plate(Rect2(px - 8, pyy - 8, cw2 + 14, 21), hc, 5.0)
		pyy += 24.0
	_plate(Rect2(px - 8, pyy - 8, cw2 + 14, 21), hc, 5.0)
	_plate(Rect2(px - 8, pyy + 16, cw2 + 14, 21), hc, 5.0)
	# 1) arme principale
	var arm_name: String = str(m.data.arms).split(" + ")[0].to_upper()
	if m.lost.has("arm_r"):
		arm_name = "LAME SECONDAIRE"
	_txt(Vector2(px, py), "BRAS DROIT", 6, dim)
	_txt(Vector2(px, py + 8), arm_name, 7, hc)
	if m.lost.has("arm_r") or Mech.MELEE_WEAPON.has(m.cls):
		_txt(Vector2(px, py + 21), "TIR = LAME" if m.lost.has("arm_r") else "TIR = FRAPPE", 10, hc)
	elif m.reload_t > 0.0:
		var rk: float = m.reload_progress()
		var rtxt := "BROUILLE" if m.jam_t > 0.0 else ("ENRAYE" if m.reload_fb < 0.0 else "RECHARGE")
		_txt(Vector2(px, py + 21), rtxt, 10, red if blink or m.reload_fb < 0.0 else hc)
		# barre de rechargement actif : la zone claire = appuyer sur RECHARGER
		var rb := Rect2(px, py + 25, cw2, 5)
		ui.draw_rect(rb, Color(0, 0, 0, 0.6))
		if not m.reload_tried:
			ui.draw_rect(Rect2(rb.position.x + rb.size.x * Mech.RELOAD_WIN.x, rb.position.y, rb.size.x * (Mech.RELOAD_WIN.y - Mech.RELOAD_WIN.x), rb.size.y), Color(1, 1, 1, 0.55))
		ui.draw_rect(Rect2(rb.position.x, rb.position.y + 1, rb.size.x * rk, rb.size.y - 2), hc)
		ui.draw_rect(Rect2(rb.position.x + rb.size.x * rk - 1, rb.position.y - 2, 2, rb.size.y + 4), Color(1, 1, 1))
	else:
		_txt(Vector2(px, py + 22), "%d" % m.ammo, 15, Color(1, 0.9, 0.4) if m.hot_mag else hc)
		if m.reload_fb > 0.0 or m.hot_mag:
			_txt(Vector2(px, py + 31), "PARFAIT  +25%", 6, Color(1, 0.9, 0.4))
		_txt(Vector2(px + 20, py + 22), "/ %d" % m.data.mag, 8, dim)
		for kk in m.data.mag:
			ui.draw_rect(Rect2(px + 44 + (kk % 8) * 6, py + 13 + (kk / 8) * 5, 4, 3), hc if kk < m.ammo else Color(hc.r, hc.g, hc.b, 0.18))
	py += 36.0
	# 2) arme 2
	if m.held_part != "":
		_txt(Vector2(px, py), "ARME 2", 6, dim)
		_txt(Vector2(px, py + 8), "LANCER LE BRAS", 7, Color(1, 0.9, 0.4) if blink else hc)
		ui.draw_rect(Rect2(px, py + 11, cw2, 1), Color(hc.r, hc.g, hc.b, 0.2))
		py += 24.0
	elif str(m.data.get("secondary_name", "")) != "":
		var s2_ready: bool = m.sec_cd <= 0.0 and m.jam_t <= 0.0
		_txt(Vector2(px, py), "ARME 2", 6, dim)
		_txt(Vector2(px, py + 8), str(m.data.secondary_name), 7, Color(1, 1, 1) if s2_ready else dim)
		_txt(Vector2(px, py + 8), "PRET" if s2_ready else "%.1f s" % m.sec_cd, 7, hc if s2_ready else dim, HORIZONTAL_ALIGNMENT_RIGHT, cw2)
		ui.draw_rect(Rect2(px, py + 11, cw2, 1), Color(hc.r, hc.g, hc.b, 0.2))
		ui.draw_rect(Rect2(px, py + 11, cw2 * (1.0 - m.sec_cd / m.data.secondary_cd), 1), hc)
		py += 24.0
	# 3) spéciale
	var sp_ready: bool = m.special_cd <= 0.0 and m.jam_t <= 0.0
	_txt(Vector2(px, py), "SPECIALE", 6, dim)
	_txt(Vector2(px, py + 8), str(m.data.special_name), 7, (Color(1, 1, 1) if blink else hc) if sp_ready else dim)
	_txt(Vector2(px, py + 8), "PRET" if sp_ready else ("BROUILLE" if m.jam_t > 0.0 else "%.1f s" % m.special_cd), 7, hc if sp_ready else dim, HORIZONTAL_ALIGNMENT_RIGHT, cw2)
	ui.draw_rect(Rect2(px, py + 11, cw2, 1), Color(hc.r, hc.g, hc.b, 0.2))
	ui.draw_rect(Rect2(px, py + 11, cw2 * (1.0 - m.special_cd / m.data.special_cd), 1), hc)
	py += 24.0
	# 4) parade
	var pc2 := hc if m.parry_cd <= 0.0 else dim
	_txt(Vector2(px, py), "DEFENSE", 6, dim)
	_txt(Vector2(px, py + 8), "GARDE" if m.guarding else "PARADE", 7, Color(1, 1, 0.5) if m.state == "parry" else pc2)
	_txt(Vector2(px, py + 8), "PRET" if m.parry_cd <= 0.0 else "...", 7, pc2, HORIZONTAL_ALIGNMENT_RIGHT, cw2)
	_hud_reset()
	# --- alerte DAMAGE
	if v.hurt > 0.15 and blink:
		_txt(Vector2(cx - 40, cy - 30), "DAMAGE", 10, red, HORIZONTAL_ALIGNMENT_CENTER, 80)

# ================================================================ en ligne

var net: Net
var net_on := false # un match ou un choix en ligne est en cours
var net_me := 0
var net_tick := 0 # image de simulation synchronisée
var net_cur := 0
var net_stall := false
var net_delay := 4
var stall_t := 0.0
var quit_ask := 0.0
var net_msg := ""
var ip_text := ""
var ip_focus := false
var lan_pick := ""
var hangar_bg: Node3D
var hangar_size := Vector2.ZERO
var friends_open := false
var friends_sent := {}
var friends_scroll := 0
var hangar_spin := 0.0
var hangar_discs := []
var bind_wait := [] # [joueur, action] en attente d'une touche (joueur 10+n : manette n)
var ctrl_tab := 0 # écran COMMANDES : onglet (0 J1, 1 J2, 2.. manettes)
var pad_hl_next := -1
var pad_hl := -1 # bouton de manette survolé dans l'écran COMMANDES
var pad_tab := 0 # écran COMMANDES : manette affichée


func _go_online() -> void:
	if net_on:
		net_on = false
	net.close()
	net.init_steam()
	get_tree().paused = false
	paused = false
	_set_mode("online")
	_demo_world()
	ip_focus = false


func _on_net_connected() -> void:
	# Liaison établie : on passe au choix des mechas, à deux
	net_on = true
	net_me = net.me
	versus = true
	net_msg = ""
	ready_p = [false, false, false, false, false]
	sfx.play("ok")
	_go_select()
	if net.is_host:
		net.send(["arena", arena_id, teams, goal_i, time_i])


func _on_net_lost(reason: String) -> void:
	var was_on := net_on
	net_on = false
	net_msg = reason
	if was_on or mode in ["select", "intro", "fight", "ko", "result"]:
		_go_online()
	net_msg = reason
	sfx.play("ko")


func _send_pick() -> void:
	net.send(["pick", net_me, sel[net_me][1], ready_p[net_me], paints[net_me]])


func _on_net_message(msg: Array) -> void:
	match str(msg[0]):
		"vote_open":
			if mode == "select":
				_go_vote()
		"vote":
			if net.is_host and mode == "vote" and msg.size() > 2:
				var vp := int(msg[1])
				if vp >= 0 and vp < 5:
					votes[vp] = clampi(int(msg[2]), -1, Arena.NAMES.size() - 1)
					net.send(["votes", votes])
		"votes":
			if mode == "vote" and msg.size() > 1 and msg[1] is Array:
				for i in mini(5, (msg[1] as Array).size()):
					if i != net_me:
						votes[i] = int(msg[1][i])
		"vote_end":
			if mode == "vote" and msg.size() > 1:
				arena_id = clampi(int(msg[1]), 0, Arena.NAMES.size() - 1)
				vote_win = arena_id
				vote_done_t = 0.0
				sfx.play("ok")
		"pick":
			var o := int(msg[1])
			if o < 0 or o > 4 or o == net_me:
				return
			sel[o][1] = clampi(int(msg[2]), 0, MechData.CLASSES.size() - 1)
			if msg.size() > 4 and typeof(msg[4]) == TYPE_ARRAY and msg[4].size() >= 3:
				paints[o] = _paint_from(msg[4])
			ready_p[o] = bool(msg[3])
			if mode == "select":
				_make_preview()
				_net_try_start()
		"arena":
			arena_id = clampi(int(msg[1]), 0, Arena.NAMES.size() - 1)
			if msg.size() > 2:
				teams = bool(msg[2])
			if msg.size() > 4:
				goal_i = clampi(int(msg[3]), 0, GOALS.size() - 1)
				time_i = clampi(int(msg[4]), 0, TIMES.size() - 1)
		"reindex":
			# un joueur est parti au hangar : nouveau numéro de joueur
			net_me = net.me
			ready_p = [false, false, false, false, false]
			if mode == "select":
				_make_preview()
				_send_pick()
		"roster":
			# un joueur de plus : tout le monde repasse « pas prêt »
			ready_p = [false, false, false, false, false]
			if net.is_host:
				net.send(["arena", arena_id, teams, goal_i, time_i])
			if mode == "select":
				_make_preview()
				_send_pick()
		"start":
			if net.is_host:
				return
			# l'hôte lance le match : même graine, mêmes mechas, même délai
			var cl: Array = msg[2]
			for k in mini(cl.size(), 4):
				sel[k][1] = int(cl[k])
			net_delay = int(msg[3])
			net.n_players = int(msg[4])
			if msg.size() > 5:
				arena_id = int(msg[5])
			if msg.size() > 6:
				teams = bool(msg[6])
			if msg.size() > 8:
				goal_i = clampi(int(msg[7]), 0, GOALS.size() - 1)
				time_i = clampi(int(msg[8]), 0, TIMES.size() - 1)
			_start_match(int(msg[1]))
		"steam_joining":
			if mode != "online":
				_go_online()


## L'hôte lance le match quand les deux joueurs sont prêts.
func _net_try_start() -> void:
	if not net.is_host or mode != "select" or net.n_players < 2:
		return
	for k in net.n_players:
		if not ready_p[k]:
			return
	net.send(["vote_open"])
	_go_vote()


## L'hôte lance le match en ligne (après le vote de l'arène).
func _net_launch() -> void:
	var seed := randi() % 1000000000
	net_delay = net.suggested_delay()
	var cl := []
	for k in net.n_players:
		cl.append(sel[k][1])
	net.send(["start", seed, cl, net_delay, net.n_players, arena_id, teams, goal_i, time_i])
	_start_match(seed)


func _online_action(a: String) -> void:
	if a in ["back", "back_pad", "quit"]:
		if net.transport != "":
			net.close()
			net.status = ""
		else:
			_go_title_to("play", "online")
		sfx.play("menu")
	match a:
		"host_ip":
			net_msg = ""
			net.enet_host()
			sfx.play("ok")
		"join_ip", "join_lan":
			net_msg = ""
			var ip := ip_text.strip_edges()
			if a == "join_lan":
				ip = lan_pick
			if ip == "":
				ip_focus = true
				net_msg = "TAPEZ L'ADRESSE IP DE L'HOTE"
				return
			_save_settings()
			net.enet_join(ip)
			sfx.play("ok")
		"ip_field":
			ip_focus = true
		"steam_host":
			if net.steam_ok:
				net_msg = ""
				net.steam_host()
				sfx.play("ok")
		"steam_invite":
			_open_invite()
		"friends_close":
			friends_open = false
		"cancel":
			net.close()
			net.status = ""
			sfx.play("menu")


## Saisie de l'adresse IP (chiffres, points, deux-points, lettres d'un nom).
func _ip_key(e: InputEventKey) -> bool:
	if mode != "online" or net.transport != "":
		return false
	if e.keycode == KEY_V and e.ctrl_pressed:
		ip_text = DisplayServer.clipboard_get().strip_edges().substr(0, 60)
		ip_focus = true
		return true
	if not ip_focus:
		return false
	if e.physical_keycode == KEY_BACKSPACE:
		ip_text = ip_text.substr(0, maxi(0, ip_text.length() - 1))
		return true
	if e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_online_action("join_ip")
		return true
	if e.physical_keycode == KEY_ESCAPE:
		ip_focus = false
		return true
	var ch := char(e.unicode) if e.unicode > 0 else ""
	if ch != "" and ch.length() == 1 and (ch.is_valid_int() or ch in [".", ":", "-"] or (ch.to_lower() >= "a" and ch.to_lower() <= "z")):
		if ip_text.length() < 60:
			ip_text += ch
		return true
	return false


func _draw_online(size: Vector2) -> void:
	_stripes(Rect2(0, 0, size.x, size.y), Color(0.13, 0.12, 0.14, 0.95))
	_txt(Vector2(0, 34), "EN LIGNE", 24, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	ui.draw_rect(Rect2(size.x / 2 - 50, 38, 100, 2), MENU_ORANGE)
	var cx := size.x / 2
	if net.transport != "":
		# Attente : hébergement, connexion, salon Steam
		var dots := ".".repeat(int(mode_t * 2) % 4)
		_txt(Vector2(0, 90), net.status + dots, 12, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.transport == "enet" and net.is_host:
			var ips := Net.local_ips()
			_txt(Vector2(0, 112), "Donnez a l'autre joueur votre adresse IP :", 9, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 128), "  /  ".join(ips) if not ips.is_empty() else "(aucune adresse locale)", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 146), "Meme reseau : cette adresse suffit. Par Internet : votre IP publique, et le port %d" % Net.PORT, 8, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			_txt(Vector2(0, 157), "(UDP) ouvert sur votre box. Plus simple par Internet : le salon Steam.", 8, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if net.transport == "steam" and net.is_host and net.lobby_id != 0:
			_button(Rect2(cx - 70, 120, 140, 18), "INVITER DES AMIS STEAM", "act:steam_invite", Color(0.5, 0.8, 1))
		_button(Rect2(cx - 50, size.y - 40, 100, 18), "ANNULER", "act:cancel")
		return
	var y := 56.0
	# Steam
	_txt(Vector2(0, y), "STEAM (SPACEWAR)", 11, Color(0.5, 0.8, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if net.steam_ok:
		_button(Rect2(cx - 90, y + 6, 180, 16), "CREER UN SALON STEAM (JUSQU'A 5)", "act:steam_host", Color(0.5, 0.8, 1))
		_txt(Vector2(0, y + 31), "Connecte : %s. Pour rejoindre : acceptez l'invitation d'un ami dans Steam." % net.steam_name, 7, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	else:
		var why := "Indisponible : ouvrez Steam et connectez-vous, puis relancez le jeu." if Engine.has_singleton("Steam") else "Indisponible : posez les fichiers Steam (dll + steam_appid.txt) a cote de DEADFRAME.exe."
		_txt(Vector2(0, y + 16), why, 8, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# LAN : parties annoncées sur le réseau local
	y = 102.0
	_txt(Vector2(0, y), "RESEAU LOCAL (LAN)", 11, Color(0.6, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var games: Array = net.lan_games.keys()
	if games.is_empty():
		_txt(Vector2(0, y + 13), "Recherche de parties" + ".".repeat(int(mode_t * 2) % 4) + "  (l'autre joueur clique HEBERGER ci-dessous)", 8, Color(0.6, 0.65, 0.6), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for gi in mini(games.size(), 2):
		var gip: String = games[gi]
		_button(Rect2(cx - 110, y + 5 + gi * 19, 220, 16), "REJOINDRE  %s  (%s)" % [net.lan_games[gip].name, gip], "lan:" + gip, Color(0.6, 1, 0.5))
	# IP
	y = 152.0
	_txt(Vector2(0, y), "CONNEXION DIRECTE (IP)", 11, Color(1, 0.8, 0.5), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(cx - 150, y + 8, 120, 18), "HEBERGER", "act:host_ip", Color(1, 0.8, 0.5))
	var fr := Rect2(cx - 20, y + 8, 110, 18)
	var over := _hit(fr, "act:ip_field")
	ui.draw_rect(fr, Color(0.1, 0.08, 0.12, 0.95))
	ui.draw_rect(fr, Color(1, 0.85, 0.3) if (ip_focus or over) else Color(0.5, 0.45, 0.4), false, 1.0)
	var shown := ip_text
	if ip_focus and int(mode_t * 2.5) % 2 == 0:
		shown += "_"
	if shown == "":
		_txt(Vector2(fr.position.x + 4, fr.position.y + 12), "adresse IP de l'hote", 8, Color(0.5, 0.5, 0.55))
	else:
		_txt(Vector2(fr.position.x + 4, fr.position.y + 12), shown, 9, Color.WHITE)
	_button(Rect2(cx + 95, y + 8, 60, 18), "REJOINDRE", "act:join_ip", Color(1, 0.8, 0.5))
	_txt(Vector2(0, y + 40), "Cliquez sur la case et tapez l'adresse (CTRL+V pour coller). Port %d (UDP)." % Net.PORT, 8, Color(0.75, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if net_msg != "" or net.status != "":
		_txt(Vector2(0, y + 62), net_msg if net_msg != "" else net.status, 10, Color(1, 0.45, 0.35), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(cx - 50, size.y - 32, 100, 18), "RETOUR", "act:back")


## Inviter des amis Steam : overlay Steam s'il est là, et toujours la liste
## d'amis en ligne dans le jeu (l'overlay peut être désactivé ou bloqué).
var friends_rows := 10


## Reste-t-il des amis à faire défiler dans ce sens ?
func _friends_more(dirn: int) -> bool:
	var n := net.steam_friends().size()
	return friends_scroll + dirn >= 0 and friends_scroll + dirn <= n - friends_rows


func _open_invite() -> void:
	if net.overlay_ok():
		net.steam_invite()
	friends_open = true
	sfx.play("menu")


## Panneau « INVITER DES AMIS » : un clic sur un ami lui envoie l'invitation
## Steam ; il la reçoit dans Steam et rejoint directement le salon.
func _draw_friends(size: Vector2) -> void:
	if not friends_open or net.transport != "steam" or not net.steam_ok:
		return
	var w := 220.0
	var r := Rect2(size.x / 2 - w / 2, 40, w, size.y - 70)
	ui.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	ui.draw_rect(r, Color(0.05, 0.05, 0.06, 0.97))
	ui.draw_rect(r, MENU_ORANGE, false, 1.5)
	_txt(Vector2(r.position.x, r.position.y + 14), "INVITER DES AMIS STEAM", 10, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, w)
	var fl := net.steam_friends()
	if fl.is_empty():
		_txt(Vector2(r.position.x, r.position.y + 40), "Aucun ami Steam en ligne.", 7, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w)
	var rows := int((r.size.y - 56) / 14.0)
	friends_rows = rows
	friends_scroll = clampi(friends_scroll, 0, maxi(0, fl.size() - rows))
	for i in mini(fl.size() - friends_scroll, rows):
		var fi: int = i + friends_scroll
		var fid: int = fl[fi][0]
		var br := Rect2(r.position.x + 8, r.position.y + 24 + i * 14.0, w - 20, 12)
		var sent: bool = friends_sent.has(fid)
		var over := _hit(br, "finv:%d" % fid)
		ui.draw_rect(br, Color(1, 1, 1, 0.14) if over else Color(0.1, 0.1, 0.12))
		_txt(Vector2(br.position.x + 4, br.position.y + 9), str(fl[fi][1]), 7, Color(0.92, 0.92, 0.95))
		_txt(Vector2(br.position.x, br.position.y + 9), "INVITE  " if sent else "INVITER >  ", 7, Color(0.5, 1, 0.4) if sent else Color(0.5, 0.8, 1), HORIZONTAL_ALIGNMENT_RIGHT, br.size.x)
	# barre de défilement et compteur
	if fl.size() > rows:
		var tr := Rect2(r.end.x - 9, r.position.y + 24, 3, rows * 14.0 - 2)
		ui.draw_rect(tr, Color(1, 1, 1, 0.1))
		var th := maxf(8.0, tr.size.y * rows / fl.size())
		var ty := tr.position.y + (tr.size.y - th) * friends_scroll / maxf(1.0, fl.size() - rows)
		ui.draw_rect(Rect2(tr.position.x, ty, tr.size.x, th), MENU_ORANGE)
		_txt(Vector2(r.position.x, r.end.y - 24), "%d - %d / %d   (molette ou croix pour defiler)" % [friends_scroll + 1, mini(fl.size(), friends_scroll + rows), fl.size()], 6, Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w)
	_button(Rect2(r.position.x + w / 2 - 40, r.end.y - 18, 80, 13), "FERMER", "act:friends_close")




# ---------------------------------------------------------------- hangar des mechas
## Grand hangar industriel : chaque mecha est suspendu par des chaînes.
## Celui qu'on choisit est au premier plan et montre ses attaques sur un mannequin.

const GARAGE_O := Vector3(0, 160, 0)
const GARAGE_LIFT := 1.6 # hauteur des pieds au-dessus du sol (suspendu)
var garage_i := 0
var garage_node: Node3D
var garage_dyn: Node3D # chaînes et socles, refaits à chaque choix
var garage_demo: DemoInput
var garage_t := 0.0


func _go_garage() -> void:
	_clear_world()
	_set_arena(11)
	_set_mode("garage")
	_set_views(1)
	garage_i = clampi(int(sel[0][1]), 0, MechData.CLASSES.size() - 1)
	if garage_node == null:
		_garage_build()
	garage_node.visible = true
	if hangar_bg:
		hangar_bg.visible = false
	_garage_spawn()


func _leave_garage() -> void:
	_clear_world()
	fighting = false
	_set_mode("title")
	_demo_world()
	title_sub = ""
	menu_i = MAIN_IDS.find("garage")
	sfx.play("menu")


func _garage_pick(i: int) -> void:
	var n := MechData.CLASSES.size()
	garage_i = (i % n + n) % n
	sfx.play("menu")
	_garage_spawn()


func _garage_build() -> void:
	garage_node = Node3D.new()
	world.add_child(garage_node)
	var o := GARAGE_O
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.8, 1.0)
	light.light_energy = 2.4
	light.omni_range = 40.0
	garage_node.add_child(light)
	light.global_position = o + Vector3(2, 14, 6)


## Chaîne : maillons qui alternent de sens, du point a (bas) au point b (haut).
func _garage_chain(parent: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var d := b - a
	var n := int(d.length() / 0.34)
	for i in n:
		var p := a + d * (float(i) + 0.5) / float(n)
		var l := PS1.part(parent, "box", Vector3(0.1, 0.34, 0.22) if i % 2 == 0 else Vector3(0.22, 0.34, 0.1), p, mat)
		l.look_at(p + d.normalized(), Vector3.FORWARD if absf(d.normalized().y) > 0.9 else Vector3.UP)
		l.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func _garage_spawn() -> void:
	_clear_world()
	if garage_dyn:
		garage_dyn.queue_free()
	garage_dyn = Node3D.new()
	garage_node.add_child(garage_dyn)
	var o := GARAGE_O
	var n := MechData.CLASSES.size()
	var chain := PS1.material(Color(0.3, 0.32, 0.38), "plate")
	var hook := PS1.material(Color(0.2, 0.7, 1.0), "metal", 1.6)
	# 0 = mecha choisi (devant), 1-3 = voisins suspendus au fond, 4 = mannequin
	# (5 mechas au plus : les tableaux par joueur en ont 5)
	var slots := [
		[0, Vector3(0, GARAGE_LIFT, 0), Vector3(1, 0, 0)],
		[-1, Vector3(-7, GARAGE_LIFT, -8), Vector3(0, 0, 1)],
		[1, Vector3(7, GARAGE_LIFT, -8), Vector3(0, 0, 1)],
		[2, Vector3(17, GARAGE_LIFT, -9), Vector3(0, 0, 1)],
	]
	for si in slots.size():
		var cls: String = MechData.CLASSES[(garage_i + int(slots[si][0]) + n) % n]
		_garage_mech(cls, o + slots[si][1], slots[si][2], 0, si)
		var base: Vector3 = o + slots[si][1]
		# socle invisible sous les patins (le mecha ne tombe pas) et chaînes aux épaules
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(3, 0.4, 3)
		cs.shape = bx
		sb.add_child(cs)
		garage_dyn.add_child(sb)
		sb.global_position = base - Vector3.UP * 0.2
		var side := Vector3(-slots[si][2].z, 0, slots[si][2].x)
		for sgn in [-1.0, 1.0]:
			var sh: Vector3 = base + Vector3.UP * 4.1 + side * 1.15 * sgn
			_garage_chain(garage_dyn, sh, Vector3(sh.x, o.y + 23.0, sh.z), chain)
			PS1.part(garage_dyn, "box", Vector3(0.5, 0.35, 0.5), sh, hook)
		# crochet de grue et barre d'écartement au-dessus
		PS1.part(garage_dyn, "box", Vector3(0.4, 0.4, 3.2) if absf(side.z) > 0.5 else Vector3(3.2, 0.4, 0.4), base + Vector3.UP * 7.5, hook)
	# mannequin d'essai sur une caisse, face au mecha choisi
	var dpos := o + Vector3(6.2, GARAGE_LIFT, 0)
	PS1.part(garage_dyn, "box", Vector3(3.2, GARAGE_LIFT, 3.2), o + Vector3(6.2, GARAGE_LIFT * 0.5, 0), PS1.material(Color(0.12, 0.13, 0.16), "plate"))
	_garage_mech("heavy", dpos, Vector3(-1, 0, 0), 1, 4)
	var dummy: Mech = mechs[4]
	dummy.set_meta("garage_dummy", true)
	var me: Mech = mechs[0]
	me.target = dummy
	dummy.target = me
	for i in range(1, 4):
		mechs[i].target = dummy
	garage_demo = me.input
	garage_demo.active = false
	garage_demo.t = 0.0
	fighting = true


func _garage_mech(cls: String, pos: Vector3, dir: Vector3, team: int, slot: int) -> void:
	var m := Mech.new()
	world.add_child(m)
	m.setup(self, MechData.frame_of(cls), cls, slot)
	m.set_meta("paint", "")
	m.input = DemoInput.new()
	m.team = team
	m.global_position = pos
	m.look_dir = dir
	m.yaw = atan2(dir.x, dir.z)
	m.set_meta("garage_home", pos)
	mechs.append(m)


## Chaque image : les mechas restent accrochés, le mannequin ne casse jamais,
## le mecha choisi a toujours munitions et capacités prêtes pour la démo.
func _garage_tick() -> void:
	if mode != "garage":
		return
	for m: Mech in mechs:
		if not is_instance_valid(m):
			continue
		var home: Vector3 = m.get_meta("garage_home", m.global_position)
		m.global_position = home
		m.velocity = Vector3.ZERO
		m.heat = 0.0
		m.overheat = 0.0
		if m.has_meta("garage_dummy"):
			m.hp = m.max_hp
			for pp in m.part_hp:
				m.part_hp[pp] = m.max_hp * float(MechData.PARTS[pp][0])
	var me: Mech = mechs[0] if mechs.size() > 0 else null
	if me and garage_demo:
		# pendu : face à la caméra ; en démo : tourné vers le mannequin
		var dir := Vector3(1, 0, 0) if garage_demo.active else Vector3(0.3, 0, 1).normalized()
		me.look_dir = dir
		me.yaw = atan2(dir.x, dir.z)
		me.special_cd = 0.0
		me.sec_cd = 0.0
		if garage_demo.t > 9.6 or not garage_demo.active:
			me.ammo = int(me.data.mag)


func _garage_cam(cam: Camera3D, delta: float) -> void:
	garage_t += delta
	var c := GARAGE_O + Vector3(1.2, 5.2, -1.5)
	var a := 0.35 + sin(garage_t * 0.18) * 0.12
	cam.global_position = c + Vector3(sin(a) * 5.0, 0.6, cos(a) * 16.0)
	cam.look_at(c)
	cam.fov = 64.0


func _draw_garage(size: Vector2) -> void:
	_txt(Vector2(0, 22), "HANGAR", 18, MENU_ORANGE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_button(Rect2(8, 8, 60, 14), "RETOUR", "act:back")
	var n := MechData.CLASSES.size()
	# liste des mechas à gauche
	for ci in n:
		var cd: Dictionary = MechData.make(MechData.frame_of(MechData.CLASSES[ci]), MechData.CLASSES[ci])
		var r := Rect2(8 + (ci % 2) * 48.0, 30 + (ci / 2) * 14.0, 46, 12.5)
		var on := ci == garage_i
		ui.draw_rect(r.grow(1), Color(0.35, 0.33, 0.36))
		ui.draw_rect(r, Color(1, 0.45, 0.08) if on else Color(0.02, 0.02, 0.03, 0.85))
		_hit(r, "gar:%d" % ci)
		if r.has_point(mouse_v) and not on:
			ui.draw_rect(r, Color(1, 1, 1, 0.1))
		_txt(Vector2(r.position.x + 3, r.position.y + 9.0), str(cd.class_title), 7, Color(0.05, 0.04, 0.03) if on else Color(0.92, 0.92, 0.92))
	# fiche à droite
	var d: Dictionary = MechData.make(MechData.frame_of(MechData.CLASSES[garage_i]), MechData.CLASSES[garage_i])
	var col: Color = d.glow
	var w := 150.0
	var x := size.x - w - 8
	var y := 30.0
	_plate(Rect2(x, y, w, 196), col, 7.0)
	_txt(Vector2(x + 6, y + 14), str(d.class_title), 13, col)
	_txt(Vector2(x + 6, y + 24), str(d.role), 7, Color(0.85, 0.85, 0.9))
	_txt(Vector2(x + 6, y + 33), str(d.style), 7, Color(0.7, 0.7, 0.75))
	var keys: Array = d.bars.keys()
	for bi in keys.size():
		var byy := y + 40 + bi * 9
		_txt(Vector2(x + 6, byy + 6), str(keys[bi]), 7, Color(0.75, 0.75, 0.8))
		for b in 5:
			ui.draw_rect(Rect2(x + 58 + b * 17, byy + 1, 15, 5), col if b < int(d.bars[keys[bi]]) else Color(0.25, 0.22, 0.28))
	var yy := y + 82
	var dim := Color(0.6, 0.6, 0.65)
	var val := Color(1, 0.8, 0.5)
	_txt(Vector2(x + 6, yy), "ARMES", 6, dim)
	_txt(Vector2(x + 6, yy + 9), str(d.arms), 7, val)
	if Mech.MELEE_WEAPON.has(MechData.CLASSES[garage_i]):
		var mw: Array = Mech.MELEE_WEAPON[MechData.CLASSES[garage_i]]
		_txt(Vector2(x + 6, yy + 18), "TIR = FRAPPE   ALLONGE %.1f m" % float(mw[2]), 6, Color(0.8, 0.8, 0.85))
	elif int(d.get("mag", 0)) > 0 and float(d.get("shot_dmg", 0.0)) > 0.0:
		_txt(Vector2(x + 6, yy + 18), "%d DEG / TIR   CHARGEUR %d   RECHARGE %.1f s" % [int(d.shot_dmg), int(d.mag), float(d.reload)], 6, Color(0.8, 0.8, 0.85))
	var melee_cls := Mech.MELEE_WEAPON.has(MechData.CLASSES[garage_i])
	_txt(Vector2(x + 6, yy + 30), "CORPS A CORPS : ARME" if melee_cls else "CORPS A CORPS : POINGS (DEGATS x0.5)", 6, dim)
	var md = d.melee_dmg
	var hv := float(d.heavy_dmg)
	if melee_cls:
		var wd := float(Mech.MELEE_WEAPON[MechData.CLASSES[garage_i]][1])
		md = [wd * 0.85, wd * 0.85, wd * 1.35]
	elif md is Array:
		md = [float(md[0]) * Mech.RANGED_MELEE, float(md[1]) * Mech.RANGED_MELEE, float(md[2]) * Mech.RANGED_MELEE]
		hv *= Mech.RANGED_MELEE
	var combo_txt := ""
	if md is Array:
		var parts: PackedStringArray = []
		for v in md:
			parts.append(str(int(v)))
		combo_txt = "-".join(parts)
	else:
		combo_txt = str(int(md))
	_txt(Vector2(x + 6, yy + 39), "COMBO %s   LOURD %d" % [combo_txt, int(hv)], 7, val)
	if str(d.get("secondary_name", "")) != "":
		_txt(Vector2(x + 6, yy + 51), "ARME 2", 6, dim)
		_txt(Vector2(x + 6, yy + 60), "%s   (%.0f s)" % [d.secondary_name, float(d.get("secondary_cd", 0.0))], 7, val)
	_txt(Vector2(x + 6, yy + 72), "SPECIALE", 6, dim)
	_txt(Vector2(x + 6, yy + 81), "%s   (%.0f s)" % [d.special_name, float(d.get("special_cd", 0.0))], 7, col)
	var sd := str(d.get("special_desc", "")).split("\n")
	for li in sd.size():
		_txt(Vector2(x + 6, yy + 90 + li * 8), sd[li], 6, Color(0.8, 0.8, 0.85))
	# démonstration à la demande : sinon le mecha pend, inerte
	if garage_demo:
		var br := Rect2(size.x * 0.5 - 70, size.y - 40, 140, 16)
		if garage_demo.active:
			var st := garage_demo.step_name()
			if st == "TIR" and Mech.MELEE_WEAPON.has(MechData.CLASSES[garage_i]):
				st = "FRAPPE"
			_button(br, ("DEMO : " + st) if st != "" else "ARRETER LA DEMO", "act:gar_demo", MENU_ORANGE)
		else:
			_button(br, "VOIR LES ATTAQUES", "act:gar_demo", MENU_ORANGE)
	_button(Rect2(size.x * 0.5 - 158, size.y - 40, 72, 16), "< PRECEDENT", "gar:%d" % ((garage_i + n - 1) % n))
	_button(Rect2(size.x * 0.5 + 86, size.y - 40, 72, 16), "SUIVANT >", "gar:%d" % ((garage_i + 1) % n))



# ---------------------------------------------------------------- vote de l'arène
## Avant chaque combat, chacun vote pour une arène (miniatures). L'arène la
## plus votée gagne ; égalité : tirage au sort entre les ex aequo.

const VOTE_TIME := 12.0
var votes := [-1, -1, -1, -1, -1]
var vote_cur := [0, 0, 0, 0, 0]
var vote_t := 0.0
var vote_done_t := -1.0
var vote_win := -1
var vote_thumbs := []


func _go_vote() -> void:
	_set_mode("vote")
	votes = [-1, -1, -1, -1, -1]
	vote_cur = [arena_id, arena_id, arena_id, arena_id, arena_id]
	vote_t = VOTE_TIME
	vote_done_t = -1.0
	vote_win = -1
	if vote_thumbs.is_empty():
		for i in Arena.NAMES.size():
			var pth := "res://ui/maps/arena_%d.png" % i
			vote_thumbs.append(load(pth) if ResourceLoader.exists(pth) else null)
	# les IA votent tout de suite
	if not net_on:
		for pp in fighters():
			if not _is_human(pp):
				votes[pp] = randi() % Arena.NAMES.size()


func _vote_humans() -> Array:
	var out := []
	if net_on:
		for k in net.n_players:
			out.append(k)
	else:
		for pp in fighters():
			if _is_human(pp):
				out.append(pp)
	return out


func _cast_vote(who: int, id: int) -> void:
	votes[who] = id
	sfx.play("ok" if id >= 0 else "menu")
	if net_on and not net.is_host:
		net.send(["vote", who, id])
	elif net_on:
		net.send(["votes", votes])


func _vote_tick(delta: float) -> void:
	if mode != "vote":
		return
	if vote_done_t >= 0.0:
		vote_done_t += delta
		if vote_done_t > 1.6:
			vote_done_t = -100.0
			if not net_on:
				_start_match()
			elif net.is_host:
				_net_launch()
		return
	vote_t -= delta
	if net_on and not net.is_host:
		return
	var all_in := true
	for pp in _vote_humans():
		if int(votes[pp]) < 0:
			all_in = false
	if all_in or vote_t <= 0.0:
		_resolve_vote()


func _resolve_vote() -> void:
	var counts := {}
	for v in votes:
		if int(v) >= 0:
			counts[int(v)] = int(counts.get(int(v), 0)) + 1
	var best := -1
	var tied := []
	for k in counts:
		if int(counts[k]) > best:
			best = int(counts[k])
			tied = [k]
		elif int(counts[k]) == best:
			tied.append(k)
	if not tied.is_empty():
		arena_id = int(tied[randi() % tied.size()])
	vote_win = arena_id
	vote_done_t = 0.0
	sfx.play("ok")
	if net_on:
		net.send(["vote_end", arena_id])


func _draw_vote(size: Vector2) -> void:
	ui.draw_rect(Rect2(0, 0, size.x, size.y), Color(0.01, 0.015, 0.04, 0.96))
	_txt(Vector2(0, 24), "VOTE DE L'ARENE", 18, MENU_ORANGE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if vote_done_t < 0.0:
		_txt(Vector2(0, 36), "%d s" % ceili(maxf(vote_t, 0.0)), 8, Color(0.8, 0.85, 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var na := Arena.NAMES.size()
	var cols := 5
	var gap := 6.0
	var tw := (size.x - 24.0 - gap * (cols - 1)) / cols
	var th := tw * 9.0 / 16.0
	var y0 := 46.0
	var humans := _vote_humans()
	for i in na:
		var r := Rect2(12 + (i % cols) * (tw + gap), y0 + (i / cols) * (th + 26.0), tw, th)
		var won := vote_win == i and vote_done_t >= 0.0
		var lost := vote_done_t >= 0.0 and not won
		_hit(r, "vote:%d" % i)
		var tex = vote_thumbs[i] if i < vote_thumbs.size() else null
		if tex:
			ui.draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.35 if lost else 1.0))
		else:
			ui.draw_rect(r, Color(0.1, 0.12, 0.2))
		ui.draw_rect(r, Color(1, 0.75, 0.3) if won else Color(0.3, 0.4, 0.6, 0.8), false, 2.0 if won else 1.0)
		_txt(Vector2(r.position.x, r.end.y + 9), Arena.NAMES[i], 7, Color(1, 0.8, 0.45) if won else Color(0.85, 0.87, 0.92), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		# votes : une pastille par joueur, à sa couleur
		var nv := 0
		for pp in 5:
			if int(votes[pp]) == i:
				ui.draw_rect(Rect2(r.position.x + 3 + nv * 9, r.position.y + 3, 7, 7), P_COLORS[pp])
				nv += 1
		# curseurs des joueurs humains
		if vote_done_t < 0.0:
			for hi in humans.size():
				var pp: int = humans[hi]
				if net_on and pp != net_me:
					continue
				if int(vote_cur[pp]) == i:
					var g := 2.0 + hi * 2.0
					ui.draw_rect(r.grow(g), P_COLORS[pp], false, 1.5)
					_txt(Vector2(r.end.x - 16, r.position.y + 9), "J%d" % (pp + 1), 7, P_COLORS[pp])
	if vote_done_t >= 0.0 and vote_win >= 0:
		_txt(Vector2(0, size.y - 30), Arena.NAMES[vote_win], 16, Color(1, 0.8, 0.45), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_nav_hint(size)



# ---------------------------------------------------------------- atelier de peinture
## Change la ligne choisie de l'atelier (sens : -1 ou +1).
func _atelier_change(dir: int) -> void:
	var who := atelier_p
	if who < 0:
		return
	var pt: Array = paints[who]
	while pt.size() < 8:
		pt.append(-1 if pt.size() in [5, 6] else 0)
	match ATELIER_ROWS[atelier_i]:
		"PALETTE":
			pt[0] = (int(pt[0]) + dir + PAINTS.size()) % PAINTS.size()
			pt[5] = -1
			pt[6] = -1
		"COULEUR 1":
			pt[5] = (int(pt[5]) + 1 + dir + SWATCH.size() + 1) % (SWATCH.size() + 1) - 1
		"COULEUR 2":
			pt[6] = (int(pt[6]) + 1 + dir + SWATCH.size() + 1) % (SWATCH.size() + 1) - 1
		"NEONS":
			pt[7] = (int(pt[7]) + dir + GLOWS.size()) % GLOWS.size()
		"NUMERO":
			var cur := int(pt[1]) if int(pt[1]) >= 0 else int(MechModel.SERIALS.get(MechData.CLASSES[sel[who][1]], "0"))
			pt[1] = (cur + dir + 100) % 100
		"STICKER TORSE", "STICKER EPAULE", "STICKER JAMBE":
			var k := 2 + ["STICKER TORSE", "STICKER EPAULE", "STICKER JAMBE"].find(ATELIER_ROWS[atelier_i])
			if dir > 0:
				pt[k] = _next_sticker(int(pt[k]))
			else:
				var n := MechModel.EMBLEMS.size()
				var c := int(pt[k])
				for i in n:
					c = (c + n - 1) % n
					if sticker_unlocked(c):
						break
				pt[k] = c
		"TERMINER":
			atelier_p = -1
			sfx.play("ok")
			return
	sfx.play("menu")
	_save_settings()
	_make_preview()
	if net_on:
		_send_pick()


func _draw_atelier(size: Vector2) -> void:
	var who := atelier_p
	var pt: Array = paints[who]
	var cn: String = MechData.CLASSES[sel[who][1]]
	var d: Dictionary = MechData.make(MechData.frame_of(cn), cn)
	var pal = PAINTS[int(pt[0]) % PAINTS.size()][1]
	var col1: Color = SWATCH[int(pt[5])][1] if int(pt[5]) >= 0 else (pal[0] if pal is Array else d.color)
	var col2: Color = SWATCH[int(pt[6])][1] if int(pt[6]) >= 0 else (pal[1] if pal is Array else d.color2)
	var glow = GLOWS[int(pt[7])][1]
	var gcol: Color = glow if glow is Color else d.glow
	var rh := 15.0
	var r := Rect2(size.x - 176, 56, 168, ATELIER_ROWS.size() * rh + 26)
	_panel(r, "ATELIER J%d" % (who + 1))
	for i in ATELIER_ROWS.size():
		var row: String = ATELIER_ROWS[i]
		var rr := Rect2(r.position.x + 4, r.position.y + 6 + i * rh, r.size.x - 8, rh - 2)
		var on := i == atelier_i
		ui.draw_rect(rr, MENU_ORANGE if on else Color(1, 1, 1, 0.03))
		var tc := Color(0.05, 0.04, 0.03) if on else Color(0.9, 0.9, 0.92)
		if row == "TERMINER":
			_hit(rr, "atl:%d:1" % i)
			_txt(Vector2(rr.position.x, rr.position.y + 10), row, 8, tc, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
			continue
		_txt(Vector2(rr.position.x + 4, rr.position.y + 10), row, 7, tc)
		var val := ""
		var sw = null
		match row:
			"PALETTE": val = PAINTS[int(pt[0]) % PAINTS.size()][0]
			"COULEUR 1":
				val = SWATCH[int(pt[5])][0] if int(pt[5]) >= 0 else "PALETTE"
				sw = col1
			"COULEUR 2":
				val = SWATCH[int(pt[6])][0] if int(pt[6]) >= 0 else "PALETTE"
				sw = col2
			"NEONS":
				val = GLOWS[int(pt[7])][0]
				sw = gcol
			"NUMERO": val = _serial_txt(who, cn)
			"STICKER TORSE": val = MechModel.EMBLEMS[int(pt[2])]
			"STICKER EPAULE": val = MechModel.EMBLEMS[int(pt[3])]
			"STICKER JAMBE": val = MechModel.EMBLEMS[int(pt[4])]
		var vx := rr.position.x + 78
		var bl := Rect2(vx, rr.position.y + 1, 10, rh - 4)
		var br := Rect2(rr.end.x - 12, rr.position.y + 1, 10, rh - 4)
		for side in 2:
			var bb := bl if side == 0 else br
			var ov := _hit(bb, "atl:%d:%d" % [i, -1 if side == 0 else 1])
			ui.draw_rect(bb, Color(1, 1, 1) if ov else Color(0.15, 0.15, 0.17))
			_txt(Vector2(bb.position.x, bb.position.y + 9), "<" if side == 0 else ">", 8, Color(0.05, 0.05, 0.06) if ov else Color(1, 0.6, 0.2), HORIZONTAL_ALIGNMENT_CENTER, bb.size.x)
		var tx := vx + 12
		if sw is Color:
			ui.draw_rect(Rect2(tx, rr.position.y + 2, 9, rh - 6), sw)
			ui.draw_rect(Rect2(tx, rr.position.y + 2, 9, rh - 6), Color(0, 0, 0), false, 1.0)
			tx += 11
		_txt(Vector2(tx, rr.position.y + 10), val, 7, tc, HORIZONTAL_ALIGNMENT_CENTER, br.position.x - tx)
	_txt(Vector2(r.position.x, r.end.y - 6), "HAUT/BAS : LIGNE   GAUCHE/DROITE : CHANGER", 5, Color(0.6, 0.62, 0.68), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
