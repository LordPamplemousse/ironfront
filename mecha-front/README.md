# Mecha Front

Jeu de combat de mechas **PvP** en arène, nerveux, au look **PS1** (basse résolution, sommets qui tremblent, textures qui ondulent, couleurs 15 bits tramées, brouillard). Fait avec **Godot 4.3** (moteur « Compatibility », tourne sur presque toutes les machines).

## Lancer le jeu

1. Installez [Godot 4.3 ou plus récent](https://godotengine.org/download) (version standard, pas .NET).
2. Ouvrez Godot, **Importer**, puis choisissez `mecha-front/project.godot`.
3. Appuyez sur **F5**.

Tout est généré par le code : modèles, textures, arène et bruitages. Il n'y a aucun fichier d'image ni de son à importer.

## Modes

- **1 joueur** contre l'IA (facile, normale, difficile).
- **2 joueurs** en écran partagé, au clavier ou à la manette.
- Matchs en 2 manches gagnantes, 99 secondes par manche.

## Les trois mechas

| | Chimère (biomécanique) | Éclair (électrique) | Fournaise (thermique) |
|---|---|---|---|
| Style | Mêlée et régénération | Vitesse, 3 dashs | Tank qui cogne fort |
| Tir | Cracheur d'acide en cloche, empoisonne (3 coups) | Canon à foudre perçant, très rapide (4 coups) | Roquettes à tête chercheuse et explosion (2 coups) |
| Mêlée | Griffes qui volent de la vie | Lame électrique, le 3e coup paralyse | Marteau-piston, gros recul |
| Spécial | **Vrille** : harponne et attire l'ennemi | **Onde IEM** : paralyse et bloque ses dashs | **Réacteur** : charge à pleine vitesse |
| Particularité | Se régénère après 3 s sans être touché | Le plus rapide et le plus fragile | Chaleur : +30 % de dégâts au-dessus de 60 %, surchauffe à 100 % |

## Tirs qui tabassent

Chargeurs courts, gros dégâts par tir et long rechargement : chaque tir repousse le mecha, fait sauter la caméra et lance un flash au bout du canon. Quand le chargeur est vide, il faut 2 à 3 secondes pour recharger. C'est le moment de passer au corps à corps ou d'esquiver.

## Pas de barre de vie : démembrement

L'état d'un mecha se lit sur lui. À 70 % de vie, il perd la **tête**. À 45 %, le **bras de tir**. À 20 %, le **bras de mêlée**. Les moignons fuient (goo vert, étincelles ou feu). Au K.O., il explose en morceaux et les débris restent dans l'arène jusqu'à la manche suivante.

## Mouvements

- **Dash** : invulnérable un court instant, 2 charges (3 pour Éclair). Sauter pendant un dash donne un dash-saut avec élan.
- **Double saut** et **saut mural**, jusqu'à 2 rebonds par saut, contre les murs et les piliers.
- **Glissade** : passe sous les tirs. Sauter pendant la glissade donne un saut glissé rapide. En l'air, la glissade devient un plongeon.
- **Mêlée** : combo de 3 coups avec ruée vers l'ennemi. Le 3e coup projette. En l'air, c'est un écrasement au sol.
- La caméra reste verrouillée sur l'adversaire. La visée est automatique, tout se joue sur le placement et l'esquive.

## Commandes

Le clavier est lu par **position des touches** : sur AZERTY, les touches WASD ci-dessous sont **ZQSD**. L'écran **Commandes** du jeu affiche les noms de votre clavier.

| Action | Joueur 1 | Joueur 2 | Manette |
|---|---|---|---|
| Déplacement | ZQSD | Flèches / IJKL / pavé 8456 | Stick gauche |
| Saut | Espace | Entrée / pavé 0 / N | A |
| Dash | Maj gauche | Entrée du pavé / H | LB ou LT |
| Glissade | C | Pavé . / B | B |
| Mêlée | G | Pavé 2 / O | X |
| Tir | F | Pavé 1 / U | RB ou RT |
| Spécial | T | Pavé 3 / P | Y |
| Pause | Échap | Échap | Start |

En solo, le joueur 1 peut aussi utiliser la souris : clic gauche pour tirer, clic droit pour la mêlée, clic molette pour le spécial. Avec une seule manette en 2 joueurs, elle va au joueur 2. **F11** passe en plein écran.

## Organisation du code

- `scripts/main.gd` : menus, écran partagé, caméras, manches, interface.
- `scripts/mech.gd` : déplacements, combat, démembrement, animation procédurale.
- `scripts/mech_data.gd` : statistiques des trois mechas (pour l'équilibrage).
- `scripts/mech_model.gd` : modèles low-poly.
- `scripts/projectile.gd`, `scripts/fx.gd`, `scripts/sfx.gd` : tirs, effets, sons synthétisés.
- `scripts/ai_input.gd`, `scripts/player_input.gd` : IA et commandes.
- `scripts/arena.gd` : l'arène « Fonderie 7 ».
- `scripts/ps1.gd` : shader et matériaux PS1.
