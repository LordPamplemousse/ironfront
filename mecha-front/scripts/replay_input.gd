class_name ReplayInput
extends PlayerInput
## Rejoue des commandes enregistrées, image par image. Sert au test de
## déterminisme (la phase 0) et servira de base au netcode.

var game
var index := 0


func poll(_delta: float) -> void:
	var f = game.replay_frame(index)
	if f == null:
		from_frame([0.0, 0.0, 0.0, 0.0, INF, INF, INF, 0])
	else:
		from_frame(f)
