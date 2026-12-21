class_name NetInput
extends PlayerInput
## Commandes d'un joueur en ligne : lues dans le tampon synchronisé du réseau,
## pour l'image de simulation en cours (les mêmes sur les deux PC).

var game
var index := 0


func poll(_delta: float) -> void:
	var f: Array = game.net.frame(index, game.net_cur)
	if f.size() >= 8:
		from_frame(f)
	else:
		from_frame(PlayerInput.new().to_frame())
