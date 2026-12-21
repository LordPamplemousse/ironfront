extends SceneTree
## Test de la phase 0 : un combat IA contre IA est enregistré (commandes de
## chaque image), puis rejoué à partir de ces seules commandes. L'état de la
## simulation doit être identique à chaque image.
##
## godot --headless --fixed-fps 60 --script res://tests/determinism_test.gd
## Options : -- seed=123 fam0=0 cls0=0 fam1=2 cls1=2 max=12000

var main
var run := 0 # 0 = enregistrement, 1 = rejeu
var frames := 0
var states := [{}, {}]
var opts := {"seed": 12345, "fam0": 0, "cls0": 0, "fam1": 2, "cls1": 2, "max": 12000}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			opts[kv[0]] = int(kv[1])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _start(replaying: bool) -> void:
	main.versus = true
	main.sel = [[opts.fam0, opts.cls0], [opts.fam1, opts.cls1]]
	main.recording = not replaying
	main._start_match(opts.seed)
	for i in 2:
		var inp: PlayerInput
		if replaying:
			inp = ReplayInput.new()
			inp.game = main
			inp.index = i
		else:
			inp = AIInput.new()
			inp.level = 0.8
			inp.me = main.mechs[i]
		main.mechs[i].input = inp
	frames = 0


func _process(_d: float) -> bool:
	if frames == 0 and main.mode == "title" and run == 0:
		_start(false)
		print("enregistrement : %s contre %s, graine %d" % [main.mechs[0].data.name, main.mechs[1].data.name, opts.seed])
	frames += 1
	if main.mode in ["intro", "fight", "ko"] and main.tick > 0:
		states[run]["%d:%d" % [main.round_n, main.tick]] = main.state_dump()
	if main.mode == "result" or frames >= opts.max:
		if run == 0:
			print("  %d images, %d manches, score %s, pieces perdues %s / %s" % [states[0].size(), main.round_n, main.wins, main.mechs[0].lost.keys(), main.mechs[1].lost.keys()])
			var rec: Dictionary = main.rec.duplicate()
			main.replay = rec
			run = 1
			_start(true)
			print("rejeu a partir de %d commandes enregistrees" % rec.size())
		else:
			_compare()
			return true
	return false


func _compare() -> void:
	var a: Dictionary = states[0]
	var b: Dictionary = states[1]
	var keys := a.keys()
	var bad := 0
	for k in keys:
		if not b.has(k):
			continue
		if a[k] != b[k]:
			if bad == 0:
				print("PREMIERE DIVERGENCE a %s" % k)
				print("  enregistrement : ", a[k].left(600))
				print("  rejeu          : ", b[k].left(600))
			bad += 1
	var common := keys.filter(func(k): return b.has(k)).size()
	print("images comparees : %d (enregistrement %d, rejeu %d)" % [common, a.size(), b.size()])
	# Les deux passes peuvent s'arrêter à quelques images d'écart (fin du
	# test) : seules les images communes comptent.
	if bad == 0 and common > 0 and common >= mini(a.size(), b.size()) - 8:
		print("RESULTAT : OK - le combat rejoue a l'identique")
	else:
		print("RESULTAT : ECHEC - %d images differentes" % bad)
