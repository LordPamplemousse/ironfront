# Mecha Front

Jeu de combat de mechas **PvP** en arène, nerveux, au look **PS1** (basse résolution, sommets qui tremblent, textures qui ondulent, couleurs 15 bits tramées, brouillard). Fait avec **Godot 4.3** (moteur « Compatibility », tourne sur presque toutes les machines).

## Jouer tout de suite (Windows)

Téléchargez **[MechaFront.exe](https://github.com/LordPamplemousse/ironfront/raw/claude/zealous-albattani-8oi606/mecha-front/MechaFront.exe)** et lancez-le. Il n'y a rien à installer : le jeu tient dans ce seul fichier.

Windows peut afficher « Windows a protégé votre ordinateur » : *Informations complémentaires* → *Exécuter quand même*.

## Ouvrir le projet dans Godot

1. Installez [Godot 4.3 ou plus récent](https://godotengine.org/download) (version standard, pas .NET).
2. Ouvrez Godot, **Importer**, puis choisissez `mecha-front/project.godot`.
3. Appuyez sur **F5**.

Tout est généré par le code : modèles, textures, arène et bruitages. Il n'y a aucun fichier d'image ni de son à importer.

## Modes

- **1 joueur** contre l'IA (facile, normale, difficile).
- **2 joueurs** en écran partagé, au clavier ou à la manette.
- Matchs en 2 manches gagnantes, 99 secondes par manche.

## 3 familles × 6 classes = 18 mechas

À l'écran de choix : **gauche/droite** change la famille, **haut/bas** change la classe.

### Familles : technologie, passif et spéciale

| | Biomécanique | Électrique | Thermique |
|---|---|---|---|
| Style | Prédateur : agressif, imprévisible | Rapide, précis, technique | Puissance et résistance |
| Passif | Armure organique (−10 % dégâts), régénération après 3 s sans être touché, vol de vie au corps à corps | Propulseurs : le plus rapide, recharge d'énergie plus rapide | Blindage lourd (−20 % dégâts). Chaleur > 60 % : +30 % de dégâts. 100 % : surchauffe |
| Effet de ses armes | Poison | Brouillage (dash bloqué) | Brûlure |
| Spéciale | **Sacrifice** : s'arrache 12 % de structure pour 6 s de frénésie (mêlée +60 %, bras-lame qui repousse sur un moignon) | **Brouillage IEM** : paralyse, puis ni dash, ni spéciale, ni rechargement, radar HS pendant 3,5 s | **Lance-flammes** : jet de 2 s à courte portée, enflamme, fait grimper la chaleur |

### Classes : rôle et armement

| Classe | Fonction | Armement (tir / mêlée) |
|---|---|---|
| Assault | Combat polyvalent | Fusil 6 coups / épée |
| Vanguard | Corps-à-corps | Bouclier (tir = parer de face) / doubles lames, grande ruée |
| Sniper | Longue distance | Railgun 1 coup, 160 dégâts, énorme recul / couteau |
| Heavy | Tank / soutien | Mitrailleuse rotative 32 coups / gros poing, dash plus coûteux, très lourd |
| Recon | Reconnaissance | Drones d'attaque qui tournent autour de l'ennemi et l'électrocutent / lame, dash moins coûteux |
| Artillery | Suppression | Salves de 3 mortiers en cloche / poing |

## Tirs qui tabassent

Chargeurs courts, gros dégâts par tir et long rechargement : chaque tir repousse le mecha, fait sauter la caméra et lance un flash au bout du canon. Chargeur vide : 2 à 4 secondes pour recharger. C'est le moment d'aller au contact ou d'esquiver.

## Pas de barre de vie : démembrement localisé

Chaque pièce a sa propre résistance, et l'endroit touché compte : tête en haut, bras sur les côtés, jambes en bas, **réacteur dans le dos**. Un petit schéma montre l'état de vos pièces et de celles de l'ennemi (vert, jaune, rouge, croix). Une pièce détruite s'arrache et vole dans l'arène. **Le combat continue :**

| Pièce | Conséquence | Et ensuite |
|---|---|---|
| Bras gauche | Arme de mêlée perdue | Coups de pied (le Biomécanique peut faire repousser un bras-lame avec Sacrifice) |
| Bras droit | Arme de tir perdue | Une **lame secondaire** sort du moignon : le bouton de tir donne une estocade |
| Une jambe | Mobilité réduite | Il boite, saute moins haut, plus de saut mural |
| Deux jambes | Immobilisé | Il rampe et bondit aux **propulseurs**. **Mode tourelle** : +30 % de dégâts et rechargement plus rapide, il reste dangereux |
| Tête | Radar et verrouillage perturbés | Visée imprécise, réticule qui tremble, écran parasité |
| Torse | Blindage réduit | Il prend nettement plus de dégâts |
| Réacteur | Puissance et énergie réduites | −20 % de dégâts, la jauge d'énergie se recharge deux fois moins vite : il faut l'économiser |

Les moignons fuient (goo vert, étincelles ou feu). Au K.O., le mecha explose en morceaux, et les débris restent dans l'arène jusqu'à la manche suivante.

## Mouvements et combat

- **Une seule jauge d'énergie (EN)** : dash, propulseurs, parade et spéciale la consomment. Elle se recharge vite au sol, lentement en l'air. La vider bloque toute dépense, donc toute esquive, pendant un peu plus d'une seconde.
- **Dash** : invulnérable un court instant. Sauter pendant un dash donne un dash-saut avec élan.
- **Propulseurs** : maintenir saut en l'air, après le double saut.
- **Double saut** et **saut mural**, jusqu'à 2 rebonds par saut, contre les murs et les piliers.
- **Glissade** : passe sous les tirs. Sauter pendant la glissade donne un saut glissé rapide. En l'air, la glissade devient un plongeon.
- **Mêlée** : combo de 3 coups, ruée vers l'ennemi s'il est devant vous. Le 3e coup projette et applique l'effet de famille. En l'air, c'est un écrasement au sol.
- **Parade parfaite** : parer juste avant l'impact sonne l'attaquant au corps-à-corps, renvoie les tirs et donne une riposte à +60 %. Une parade ratée laisse une longue récupération.
- **Pas d'enchaînement infini** : l'étourdissement diminue à chaque coup reçu d'affilée, le 3e coup ne sonne plus, et un dash ou une parade dégage d'un étourdissement normal.
- **Visée** : libre à la souris ou au stick droit, viseur au centre de l'écran (rouge sur l'ennemi). Le **verrouillage** (molette, Tab ou R3) garde l'ennemi en vue ; la souris reste utilisable pour viser une pièce.
- **Poids** : chaque mecha a une masse (inertie, pas lourds, atterrissages qui écrasent).

## Commandes

Le clavier est lu par **position des touches** : sur AZERTY, les touches WASD ci-dessous sont **ZQSD**, et Q est **A**. L'écran **Commandes** du jeu affiche les noms de votre clavier.

| Action | Joueur 1 (clavier + souris) | Joueur 2 (clavier droit) | Manette |
|---|---|---|---|
| Déplacement | ZQSD | Flèches | Stick gauche |
| Viser | Souris | Pavé 4 6 8 5 | Stick droit |
| Saut / propulseurs | Espace | Pavé 0 | A |
| Dash | Maj gauche | Entrée du pavé | LB |
| Glissade | C | Pavé . | LT ou L3 |
| Mêlée | F ou clic droit | Pavé 1 | X |
| Tir (Vanguard : bouclier) | R ou clic gauche | Pavé 2 | RT |
| Spéciale | E ou bouton souris 5 | Pavé 3 | Y ou RB |
| Parade | A (Q en QWERTY) ou bouton souris 4 | Pavé 7 | B |
| Verrouiller | Tab ou clic molette | Pavé 9 | R3 |
| Pause | Échap | Échap | Start |

Les menus se jouent aussi à la souris. Le volume, la sensibilité de visée et le plein écran se règlent dans le menu principal (et sont sauvegardés). **F11** : plein écran, **+ / −** : volume.

## Organisation du code

- `scripts/main.gd` : menus, écran partagé, caméras, manches, interface.
- `scripts/mech.gd` : déplacements, combat, dégâts par pièce, démembrement, animation procédurale.
- `data/mechs.json` : **tous les réglages** (familles, classes, pièces, jauge d'énergie). On équilibre en modifiant ce fichier, sans toucher au code.
- `scripts/mech_data.gd` : lecture de ce fichier.
- `scripts/mech_model.gd` : modèles low-poly (corps par famille, bras par classe).
- `scripts/projectile.gd`, `scripts/drone.gd`, `scripts/fx.gd`, `scripts/sfx.gd` : tirs, drones, effets, sons synthétisés.
- `scripts/ai_input.gd`, `scripts/player_input.gd`, `scripts/replay_input.gd` : IA, commandes, rejeu de commandes enregistrées.
- `scripts/arena.gd` : l'arène « Fonderie 7 ».
- `scripts/ps1.gd` : shader et matériaux PS1.

## Simulation déterministe (phase 0)

Le combat tourne à **60 images par seconde fixes** et ne dépend que des commandes des joueurs : même graine, mêmes commandes, même combat, image par image. C'est la base du futur jeu en ligne (rollback). Pour cela :

- les mechas n'utilisent pas le moteur physique de Godot : leurs collisions (capsule contre les boîtes du décor) sont calculées dans `mech.gd` ;
- tout l'aléatoire du combat passe par un générateur à graine (`main.rng`), l'aléatoire purement visuel reste à part ;
- le gel d'image à l'impact, le chrono et les manches sont comptés en images de simulation ;
- rien de ce qui est affiché (modèle animé, caméra, débris) n'influence le combat.

Le test enregistre un combat IA contre IA, le rejoue à partir des seules commandes et compare l'état à chaque image :

```bash
godot --headless --fixed-fps 60 --script res://tests/determinism_test.gd
```

Options après `--` : `seed=`, `fam0=`, `cls0=`, `fam1=`, `cls1=` (index dans `data/mechs.json`).
