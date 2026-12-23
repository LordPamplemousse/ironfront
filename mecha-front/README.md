# DEADFRAME

Jeu de combat de mechas **PvP** en arène, nerveux, au look **PS1** (basse résolution, sommets qui tremblent, textures qui ondulent, couleurs 15 bits tramées, brouillard). Fait avec **Godot 4.3** (moteur « Compatibility », tourne sur presque toutes les machines).

## Jouer tout de suite (Windows)

Téléchargez **[DEADFRAME.zip](https://github.com/LordPamplemousse/ironfront/raw/claude/zealous-albattani-8oi606/mecha-front/DEADFRAME.zip)**, extrayez-le, puis lancez `DEADFRAME/DEADFRAME.exe`. Il n'y a rien à installer. Gardez les fichiers du dossier ensemble : les dll servent au jeu par Steam.

Windows peut afficher « Windows a protégé votre ordinateur » : *Informations complémentaires* → *Exécuter quand même*.

## Ouvrir le projet dans Godot

1. Installez [Godot 4.3 ou plus récent](https://godotengine.org/download) (version standard, pas .NET).
2. Ouvrez Godot, **Importer**, puis choisissez `mecha-front/project.godot`.
3. Appuyez sur **F5**.

Tout est généré par le code : modèles, textures, arène et bruitages. Il n'y a aucun fichier d'image ni de son à importer.

## Modes

- **1 joueur** contre l'IA (facile, normale, difficile).
- **2 joueurs** en écran partagé, au clavier ou à la manette.
- **En ligne** à deux : par adresse IP, ou par un salon Steam (voir plus bas).
- Matchs en 2 manches gagnantes, sans limite de temps : la manche dure jusqu'à la destruction d'un mecha.

## Jusqu'à 4 mechas (version 0.8)

- Dans le **HANGAR**, en haut à droite : **MECHAS : 2 / 3 / 4** (1 contre 1, 1v1v1, 1v1v1v1). Chacun pour soi, le dernier debout gagne la manche.
- **1 JOUEUR** : vous contre 1 à 3 IA. **2 JOUEURS** : écran scindé (côte à côte à 2, grille 2 x 2 à 3 ou 4).
- À 3 ou 4 joueurs, il faut une **manette par joueur en plus** : J1 garde clavier + souris, J2 le clavier droit s'il n'a pas de manette, J3 et J4 jouent à la manette.
- Chaque mecha vise l'ennemi le plus proche (ou celui qu'il a verrouillé). Les tirs et les explosions touchent tout le monde.
- En ligne : toujours 1 contre 1 pour l'instant.

**Parade** : maintenez-la pour la garder levée (elle fait chauffer le mecha). La recharge démarre quand vous lâchez ou après un coup paré. Un coup lourd ne se pare qu'au bon moment.

## Direction artistique (version 0.7)

- **Caméra TPS** derrière le mecha, centrée et en hauteur : la machine entière est visible en bas de l'écran, le viseur reste dégagé. Roulis en virage et en dash, balancement des pas lourds, plongée à l'atterrissage, orbite autour de l'épave au K.O.
- **Mechas industriels** : textures « peintes » 64x64 (peinture écaillée, rayures, rouille, crasse), numéro de série au pochoir, axes d'articulation, vérins, câbles, boulons. Palette militaire (gris, noir, kaki, rouille, orange et jaune de sécurité). L'Artillery est asymétrique (caisson lance-roquettes à droite, mortier et radar à gauche).
- **Démembrement** : à l'arrachement, l'intérieur reste visible (armature, tige d'actionneur, câbles sectionnés, braise).
- **HUD cockpit** monochrome (ambre pour J1, vert pour J2) : compteur de vitesse, jauge d'énergie verticale, bande de cap, cadre de visée avec crochets de cible et distance, radar, panneau d'armes, schéma du châssis, alerte DAMAGE.
- **Menus** : logo en italique métal usé, panneaux biseautés, sélection orange ; écran de choix en **hangar** (liste des mechas, fenêtre où le mecha tourne sur un plateau) ; écran de commandes **SYSTEME**.
- **Arène Fonderie 7** (96 m) : Creuset central, Forge (piliers, combat rapproché, sauts muraux), Canal (allée de tir et passerelle), 4 tours hautes atteintes par des **tremplins**.

## 7 mechas

**Chaque classe est un mecha à part**, avec sa propre silhouette, ses couleurs, son passif, son arme secondaire et sa spéciale. Les armes sont **intégrées aux mechas** (avant-bras-canons, lanceurs d'épaule) : aucun n'a d'arme tenue en main. À l'écran de choix, **gauche/droite** (ou haut/bas) change de mecha.

| Mecha | Style et allure | Tir | Mêlée | Arme 2 | Spéciale |
|---|---|---|---|---|---|
| **Brawler** | Cogneur blindé, massif, orange. Chaleur > 60 % : +30 % de dégâts | Canon à pompe intégré au poing (2 coups) | Gros poings, meilleure projection | **Grappin** : tire l'adversaire à vous | **Lance-flammes** 2 s |
| **Blade** | Bretteur organique, vert et rouge. Se régénère, vole la vie | Aucun : TIR = bouclier (bloque de face) | Lames jumelles rapides | **Posture de contre** : le prochain coup de face est paré parfaitement | **Sacrifice** : frénésie 6 s, mêlée +60 % |
| **Heavy** | Tank jaune et noir, énorme et lent. −25 % de dégâts | Bras-canon : obus explosifs (3 coups) | Poing-masse | **Charge d'épaule** : fonce et envoie l'adversaire au loin, brise la garde | **Forteresse** 5 s : −60 % de dégâts, ni sonné ni repoussé |
| **Striker** | Duelliste fin et bleu, le plus rapide | Lanceur de poignet (3 coups) | Lames, coups rapides | **Dash-tranchant** : traverse l'adversaire | **Brouillage IEM** 3,5 s |
| **Gunner** | Soldat militaire kaki, stable | Canon d'avant-bras (5 coups) | Crosse, la plus faible | **Grenade** en cloche | **Salve de missiles** |
| **Artillery** | Batterie de siège, sable et gris, tête-périscope | Mortiers ×3 en cloche (passent par-dessus les obstacles) | Faible | **Mine** : posée au sol, explose quand l'ennemi passe | **Barrage** : 8 obus sur la zone de l'ennemi après 1 s |
| **Hybrid** | Chevalier blanc et rouge, heaume à crête | Canon d'avant-bras (5 coups) | Épée rapide | **Tir rail** : un tir perçant très puissant | **Surcharge** 5 s : dégâts +35 %, tir plus rapide |

Dans `data/mechs.json`, la clé `frame` de chaque classe choisit son châssis. Les classes Sniper et Recon y restent pour plus tard, mais ne sont pas proposées.

## Tirs qui tabassent

Gros calibres, cadence lente, chargeurs courts : chaque tir repousse le mecha, fait sauter la caméra, éjecte une grosse douille et frappe fort à l'impact (gel d'image, flash). Chargeur vide : 1,5 à 2,5 secondes pour recharger, et on peut **recharger à tout moment** (T). C'est le moment d'aller au contact ou d'esquiver.

Au corps-à-corps, chaque coup a trois temps : l'**armement** (le châssis se tord en arrière), la **frappe** (le poids est jeté en avant, avec de l'élan) et la **poursuite** (le mecha continue sur sa lancée avant de se poser). Plus le mecha est lourd, plus il met de temps à prendre et à perdre son élan.

## Pas de barre de vie : démembrement localisé

Chaque pièce a sa propre résistance, et l'endroit touché compte : tête en haut, bras sur les côtés, jambes en bas, **réacteur dans le dos**. Un petit schéma montre l'état de **vos** pièces (vert, jaune, rouge, croix) ; celui de l'ennemi ne s'affiche pas, il faut le juger à l'œil (pièces arrachées, fuites, fumée). Une pièce détruite s'arrache et vole dans l'arène. **Le combat continue :**

| Pièce | Conséquence | Et ensuite |
|---|---|---|
| Bras gauche | Arme de mêlée perdue | Coups de pied |
| Bras droit | Arme de tir perdue | Une **lame secondaire** sort du moignon : le bouton de tir donne une estocade |
| Une jambe | Mobilité réduite | Il boite, saute moins haut, plus de saut mural |
| Deux jambes | Immobilisé | Il rampe et bondit aux **propulseurs**. **Mode tourelle** : +30 % de dégâts et rechargement plus rapide, il reste dangereux |
| Tête | Radar et verrouillage perturbés | Visée imprécise, réticule qui tremble, écran parasité |
| Torse | **Le mecha explose** | Manche perdue : protégez le torse |
| Réacteur | Puissance et énergie réduites | −20 % de dégâts, la jauge d'énergie se recharge deux fois moins vite : il faut l'économiser |

Les moignons fuient (étincelles, feu ou huile noire). Au K.O., le mecha explose en morceaux, et les débris restent dans l'arène jusqu'à la manche suivante.

## Mouvements et combat

- **Une seule jauge de chaleur** : dash, propulseurs, parade et spéciale font chauffer. Elle refroidit vite au sol, lentement en l'air. À 100, la surchauffe bloque dash, propulseurs, parade et spéciale pendant 1,6 s.
- **Dash** : invulnérable un court instant. Sauter pendant un dash donne un dash-saut avec élan.
- **Propulseurs** : maintenir saut en l'air, après le double saut.
- **Double saut** et **saut mural**, jusqu'à 2 rebonds par saut, contre les murs et les piliers.
- **Glissade** : passe sous les tirs. Sauter pendant la glissade donne un saut glissé rapide. En l'air, la glissade devient un plongeon.
- **Coup léger** : combo de 3 coups, ruée vers l'ennemi s'il est devant vous. Le 3e coup projette et applique l'effet du mecha (brûlure, brouillage).
- **Coup lourd** : lent à armer (visible), il **brise la garde**, envoie loin et abîme davantage les pièces. Un dash pendant l'armement l'annule (feinte). En l'air, c'est un écrasement au sol.
- **Coup chargé** : maintenir le coup lourd. La charge coûte de l'énergie et peut doubler les dégâts.
- **Projection** : coup léger + coup lourd ensemble, au contact. Elle passe à travers la parade et la garde. Ratée, elle vous laisse ouvert.
- **Parade parfaite** : parer juste avant l'impact sonne l'attaquant au corps-à-corps, renvoie les tirs et donne une riposte à +60 %.
- **Garde** : maintenir la parade. Elle ne laisse passer qu'un tiers des dégâts, mais chaque coup paré coûte de l'énergie et l'énergie ne se recharge pas. Un coup lourd ou une jauge vide **brise la garde** (sonné, ouvert). Relâcher sans avoir rien paré laisse une courte récupération.
- **Arme secondaire** : une par classe (grappin, grenade, dash-tranchant), avec son propre temps de recharge.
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
| Glissade | C | Pavé . | L3 |
| Coup léger | F ou clic droit | Pavé 1 | X |
| Coup lourd (maintenir : charge) | R | Pavé + | Y |
| Projection | léger + lourd | Pavé 1 + Pavé + | X + Y |
| Tir | clic gauche | Pavé 2 | RT |
| Arme 2 | G ou bouton souris 5 | Pavé − | LT |
| Recharger | T | Pavé / | Croix haut |
| Spéciale | E | Pavé 3 | RB |
| Parade (maintenir : garde) | A (Q en QWERTY) ou bouton souris 4 | Pavé 7 | B |
| Verrouiller (3 s, recharge 10 s) | Tab ou clic molette | Pavé 9 | R3 |
| Pause | Échap | Échap | Start |

**Toutes les touches clavier se changent** dans l'écran **Commandes** : cliquez sur une action, puis appuyez sur la nouvelle touche (Échap annule, Retour arrière efface, « Par défaut » remet tout). Les touches sont sauvegardées.

Les menus se jouent aussi à la souris. La **musique** a son propre volume dans le menu. Le volume, la sensibilité de visée et le plein écran se règlent dans le menu principal (et sont sauvegardés). **F11** : plein écran. Volume : boutons **−** et **+** du menu (principal ou pause), touches **−** et **+**, ou molette sur la ligne du volume.

## Jeu en ligne

Menu **EN LIGNE**. Les deux joueurs doivent avoir **la même version** du jeu.

**Par IP**
1. Un joueur clique **HEBERGER** : son adresse IP s'affiche.
2. L'autre la tape dans la case (ou CTRL+V) et clique **REJOINDRE**.
3. Chacun choisit son mecha et clique **PRET !** : le combat se lance.

Sur le même réseau (même box), ça marche directement. Par Internet, l'hôte doit ouvrir le **port 7777 en UDP** sur sa box et donner son IP publique, ou les deux joueurs utilisent un réseau privé virtuel (Radmin VPN, ZeroTier…).

**Par Steam (Spacewar, AppID 480)**
Steam ouvert, cliquez **CREER UN SALON ET INVITER UN AMI**, puis invitez un ami dans la fenêtre Steam ; il accepte l'invitation depuis Steam. Cela demande l'extension **GodotSteam** dans le jeu : sans elle, le menu indique « Indisponible » et seul le jeu par IP fonctionne.

**Comment ça marche** : chaque PC n'envoie que les commandes de son joueur, et les deux PC calculent le même combat (simulation déterministe). Les commandes sont jouées avec un petit délai (3 à 9 images, choisi d'après le ping) pour laisser le temps aux paquets d'arriver. Si les commandes de l'adversaire manquent, le jeu attend (« ATTENTE DE L'ADVERSAIRE »). Une empreinte de l'état est comparée toutes les 2 secondes pour détecter une désynchronisation. Pas de pause en ligne : Échap deux fois pour abandonner.

## Organisation du code

- `scripts/main.gd` : menus, écran partagé, caméras, manches, interface.
- `scripts/mech.gd` : déplacements, combat, dégâts par pièce, démembrement, animation procédurale.
- `data/mechs.json` : **tous les réglages** (châssis, classes, pièces, jauge d'énergie, temps du coup lourd, de la charge, de la projection et de la garde). On équilibre en modifiant ce fichier, sans toucher au code.
- `scripts/mech_data.gd` : lecture de ce fichier.
- `scripts/mech_model.gd` : modèles low-poly (un châssis et des bras propres à chaque mecha).
- `scripts/projectile.gd`, `scripts/drone.gd`, `scripts/fx.gd`, `scripts/sfx.gd` : tirs, drones, effets, sons synthétisés.
- `scripts/ai_input.gd`, `scripts/player_input.gd`, `scripts/replay_input.gd` : IA, commandes, rejeu de commandes enregistrées.
- `scripts/net.gd`, `scripts/net_input.gd` : jeu en ligne (IP et Steam), échange des commandes.
- `audio/music.mp3` : musique du jeu.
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

## Version 1.54

- **Frappe au coup par coup** : avec une arme de mêlée, chaque appui sur la gâchette donne un seul coup. Rester appuyé ne frappe plus en boucle ; 3 appuis = combo.
- **Tutoriel refait** : 11 à 13 étapes selon le mecha (lame ou arme à feu) : se déplacer, sauter, dash, glissade, course murale, frapper ou tirer et recharger, coups de poing, coup lourd, parade (qui renvoie les dégâts), chaleur, capacité spéciale, démembrement. Nouveau panneau : numéro d'étape, consigne courte, touches clavier et manette.
- **Menus à la manette** : le stick droit ne déplace plus de pointeur ; tout se fait à la croix (ou au stick gauche).
- **Croix corrigée** : au hangar, passer sur une classe la choisit et A valide ; Y ouvre l'atelier ; dans l'atelier, gauche/droite sur une couleur avance bien d'une teinte ; le hangar d'exposition n'a plus de cadre de sélection parasite.
- Partie en ligne : tout le monde doit avoir la 1.54.

## Version 1.53

- **Les mechas à distance retrouvent le corps à corps** (X, combo et coup lourd), mais leurs coups font **moitié moins mal** que ceux des mechas armés d'une lame. Le hangar l'indique : « CORPS A CORPS : POINGS (DEGATS x0.5) », avec les vrais dégâts affichés. Le tutoriel redemande le combo et le coup lourd à tout le monde.
- La fiche du hangar affiche aussi les vrais dégâts de combo des mechas à arme de mêlée.
- Partie en ligne : tout le monde doit avoir la 1.53.

## Version 1.52

- **Atelier de peinture** (bouton ATELIER sous le mecha, au hangar) : palette, couleur 1 et couleur 2 au choix parmi 16 teintes, couleur des néons (8 choix), numéro, et les 3 stickers. Haut/bas pour la ligne, gauche/droite pour changer, ou à la souris. Tout est sauvegardé et visible en ligne.
- **Les tirs ne traversent plus les murs** : une balle qui touche un mur s'arrête là, même très rapide ; les explosions ne blessent plus derrière un mur ; le lance-flammes non plus ; et un canon collé à un mur ne tire plus de l'autre côté.
- **Équilibrage** : les mechas de corps à corps frappent avec les vrais dégâts de leur arme (3e coup plus lourd) et ont 10 % de blindage en plus. Scatter, Hunter, Reaper, Breacher et Hybrid font moins mal ; Gunner, Spectre, Warden, Lancer et Artillery un peu plus ; Heavy plus solide.
- Partie en ligne : tout le monde doit avoir la 1.52.

## Version 1.51

- **Mechas de corps à corps** (Titan, Blade, Brawler, Ronin, Striker) : l'attaque principale est sur la gâchette de tir, comme une arme principale. Maintenir = combo continu. La portée suit l'allonge de l'arme.
- **Mechas à distance** : plus de corps à corps (ni coup léger, ni coup lourd, ni projection). Si le bras armé est arraché, la lame de secours reste sur la gâchette.
- **La parade renvoie les dégâts** : en garde, 50 % du coup reviennent à l'attaquant ; une parade parfaite lui renvoie 150 % et le sonne. Les tirs parés parfaitement repartent toujours vers le tireur.
- **Parade avec l'arme** : les mechas de corps à corps barrent l'avant avec leur lame, qui s'illumine (blanc pendant la fenêtre parfaite, ambre ensuite), au lieu du bouclier lumineux.
- **Vote de l'arène** : quand tout le monde est prêt, un écran montre les 10 arènes en miniature. Chaque joueur déplace son curseur et vote (12 s). L'arène la plus votée gagne ; égalité : tirage au sort. En solo l'IA vote aussi ; en ligne, chacun vote sur sa machine et l'hôte annonce le résultat. Le choix de l'arène a disparu du hangar.
- Partie en ligne : tout le monde doit avoir la 1.51.

## Version 1.50

- **Vraies gardes médiévales** pour les armes de corps à corps, mains ramenées devant le buste :
  - Blade (espadon) : garde de la charrue (Pflug), poignée basse, pointe montante vers le visage adverse ;
  - Ronin (nodachi) : garde haute (Vom Tag), lame dressée près de l'épaule ;
  - Titan (épée-tronçonneuse) : garde de colère (Zornhut), lame reposant derrière l'épaule ;
  - Brawler (marteau-pilon) : en travers du corps, tête haute, prêt à s'abattre ;
  - Striker (lance) : lance basse, pointe vers l'adversaire.
- Hors combat, l'arme se repose pointe vers le sol (Alber). Après chaque coupe, la lame revient dans la garde de la classe.
- Compatible en ligne avec la 1.47, la 1.48 et la 1.49.

## Version 1.49

- **Menus allégés** : plus de fiche de description à droite, plus de bandes jaunes et noires en haut et en bas.
- **Décor numérique de l'écran titre** : esplanade sombre quadrillée de néon, grand escalier central et escaliers latéraux dont les dernières marches se détachent et flottent dans le vide, blocs de données en lévitation ; deux mechas s'y affrontent.
- **Hangar dans le même style** : sol quadrillé, escalier monumental derrière les mechas suspendus, portique néon où s'accrochent les chaînes.
- Compatible en ligne avec la 1.47 et la 1.48.

## Version 1.48

- **Menu principal réduit à l'essentiel** : JOUER, ENTRAINEMENT, HANGAR, SYSTEME, QUITTER.
  - JOUER : solo, écran scindé, en ligne.
  - ENTRAINEMENT : stand de tir, tutoriel, défis.
  - SYSTEME : réglages, commandes.
- Chaque écran revient dans son sous-menu (fin de partie, hangar, commandes, réglages, défis, en ligne), pas au menu principal.
- Retour : B à la manette, Échap au clavier, clic droit à la souris. Au menu principal, Retour place la sélection sur QUITTER.
- Écran titre allégé : plus de sous-titre ni de fiche d'état, seulement la version dans un coin.
- Compatible en ligne avec la 1.47.

## Version 1.47

- **3 nouvelles arènes pensées pour le mouvement** (dash, course murale, glissade) :
  - **CIRCUIT** (arène par défaut) : trois couloirs. Sur les côtés, des murs de course en zigzag à 9 m d'écart pour traverser toute l'arène sans toucher le sol ; au centre, une place surélevée avec deux grandes pentes de glisse ; immeubles et passerelles hautes, tremplins.
  - **ANNEAU** : piste circulaire autour d'une tour, deux anneaux de murs de course décalés pour faire le tour en courant sur les murs, terrasses avec pentes de glisse, tremplins vers le sommet de la tour.
  - **CASCADE** : deux plateaux de 12 m face à face, de longues pentes de glisse vers la fosse centrale, murs suspendus au-dessus de la fosse pour traverser en hauteur, tremplins pour remonter.
- **Glisser en descente accélère** : sur une pente, la glissade prend de la vitesse et dure tant qu'on la maintient.
- **Fret numérique** : les confettis lumineux sont remplacés par de gros blocs de données en lévitation (conteneurs filaires avec glyphes, amas de voxels qui se désagrègent, piles de dalles) qui tournent lentement et « glitchent ».
- **IA** : elle prend les tremplins et saute aux propulseurs pour rejoindre un adversaire en hauteur.
- Partie en ligne : tout le monde doit avoir la 1.47.

## Version 1.46

- **Animations refaites** :
  - repos : le châssis respire sur ses patins, transfère son poids d'une jambe à l'autre, le buste balaie lentement le terrain ;
  - patinage : vraies poussées alternées (la jambe qui pousse part en arrière et vers l'extérieur, l'autre porte le poids), bascule et contre-rotation du buste, bras libre en balancier ; à pleine vitesse, position groupée de patineur de vitesse ;
  - dash : le châssis se ramasse puis part couché dans le sens du dash, genoux repliés, avec de longues flammes de propulseur ;
  - glissade : une jambe tendue devant, l'autre repliée, buste couché et vrillé, bras écarté pour l'équilibre ;
  - saut : groupé en montant, jambes qui se tendent pour l'atterrissage en descendant ; course sur les murs avec de vraies foulées.
- **Ombres portées** : un soleil projette l'ombre des mechas et du décor (l'éclairage PS1 par sommet est conservé, les néons ne sont pas assombris).
- **Arènes bleu néon** : lumière froide et reflets bleus, brouillard bleu nuit, arêtes néon sur les blocs, panneaux holographiques de glyphes qui défilent autour de l'arène, éclats numériques en lévitation qui tournent et « glitchent », pluie de données au loin.

## Version 1.45

- **Vrais coups d'épée, façon escrime médiévale** (Titan, Blade, Ronin, Brawler, Striker) :
  - la lame suit un arc courbe calculé (armement → impact devant, à hauteur d'épaule → fin du geste), le tranchant tourné dans le sens de la coupe ;
  - trois coupes qui s'enchaînent naturellement : coupe haute en diagonale depuis l'épaule (fin du geste où commence la suivante), revers horizontal, coupe de colère avec un grand armement derrière l'épaule ; le Striker garde l'estoc ;
  - la lame accélère jusqu'à l'impact puis le poids de l'arme l'emporte et la freine ; le buste vrille avec la lame, le poids recule à l'armement puis le pas part en avant à l'impact ;
  - le geste va jusqu'au bout et le mecha revient en garde (même après la fin de l'attaque), la traînée ne marque que la coupe elle-même.

## Version 1.44

- **Vrais balayages latéraux** : l'arme part loin sur le côté du mecha (bras tendu, buste vrillé presque d'un quart de tour) et balaie tout l'avant jusqu'à l'autre côté, comme une épée qu'on fait tourner. Le coup final fait un demi-tour complet du buste.

## Version 1.43

- **Frappes à l'horizontale** : plus aucun coup vertical. Les armes à deux mains enchaînent coup droit (de droite à gauche), revers (de gauche à droite) et grand balayage final accroupi ; les mechas à armes à feu finissent par un grand crochet horizontal.

## Version 1.42

- **Animations de frappe refaites** : chaque coup se joue en quatre temps (armement lent et lisible, frappe très sèche, poursuite où le poids de l'arme emporte le châssis, retour en garde). Les armes à deux mains ont trois vraies trajectoires (diagonale descendante, revers horizontal, coup final abattu au-dessus de la tête) et l'estoc du Striker part droit devant ; la jambe avant plonge, le buste vrille dans le bon sens. Les mechas à armes à feu frappent du poing ou de la crosse.
- **Traînée de l'arme** : la pointe de la lame laisse une nappe de lumière qui suit son vrai trajet, au lieu de l'éventail fixe.
- **Équilibrage** (120 duels simulés) : Lancer -12 % de dégâts ; Gunner, Scatter et Spectre -6 % ; Titan (épée 72 dégâts, plus rapide, +8 % de blindage), Brawler (61), Striker (50), Ronin (47), Artillery (+12 % dégâts, +8 % blindage) et Hybrid (+6 %, +8 %) renforcés.

## Version 1.41

- **Les nouvelles armes servent vraiment** : le Titan (épée-tronçonneuse), le Brawler (marteau-pilon), le Blade (espadon), le Ronin (nodachi) et le Striker (lance) n'ont plus d'arme à feu. Le TIR frappe avec leur arme à deux mains (dégâts et allonge propres à chaque arme : de 42 à 62 dégâts, de 3 à 4,2 m). Le Titan ne tire plus de clous, le Blade n'a plus de bouclier. Les autres classes tirent avec leur arme à feu à deux mains.
- Noms d'armes, descriptions, HUD et hangar mis à jour.
- **Pixels FIN par défaut** : c'est la direction artistique du jeu (réglable dans les options).

## Version 1.40

- **Une grosse arme à deux mains par classe** (la main gauche vient saisir l'arme, comme le sniper du Lancer) :
  - corps à corps, tenue à deux mains même pendant les coups : **épée-tronçonneuse** géante du Titan, marteau-pilon du Brawler, espadon du Blade, lance d'estoc du Striker, nodachi du Ronin ;
  - armes à feu : fusil d'assaut lourd (Gunner), lance-roquettes à quatre tubes (Artillery), fusil à baïonnette (Hybrid), minigun porté (Reaper), carabine de traque (Hunter), fusil à pompe à tambour (Scatter), canon flak (Breacher), lance-grenades à barillet (Warden), canon lourd (Heavy), fusil silencieux (Spectre).
  - Le bouclier du Breacher est rangé dans son dos. Le jeu lui-même ne change pas (mêmes dégâts, même point de tir).
- **Surchauffe et capacités** : l'onde sort maintenant du réacteur, dans le dos du mecha (jets en éventail, anneau qui s'éloigne vers l'arrière), au lieu d'une colonne vers le ciel.

## Version 1.39

- **Moins pixelisé** : la 3D est maintenant rendue en pixels « moyens » par défaut. Nouveau réglage **PIXELS** dans les options : FIN, MOYEN ou FORT (l'ancien rendu).
- **Hangar** : le mecha choisi est face à toi quand il pend ; il se tourne vers le mannequin pendant la démonstration.

## Version 1.38

- **Hangar** : les mechas pendent inertes à leurs chaînes, bras le long du corps et jambes ballantes. La démonstration des attaques ne se lance qu'avec le bouton **VOIR LES ATTAQUES** (ou A / Entrée), et s'arrête de la même façon.
- **Surchauffe plus impressionnante** : explosion de vapeur, flash et onde de choc au sol, colonne de chaleur, deux jets de vapeur qui crèvent les épaules, secousse. Pendant la surchauffe, ailettes de refroidissement rouges, lueur rouge qui éclaire le mecha et le sol, jets de vapeur par à-coups, arcs et braises.

## Version 1.37

- **Nouvel écran HANGAR** dans le menu principal : un grand hangar industriel où les mechas pendent à de grosses chaînes. On choisit une classe dans la liste (ou PRECEDENT / SUIVANT, croix de la manette) : sa fiche affiche stats, armes, dégâts, combo, arme 2, spéciale et leurs temps de recharge, et le mecha fait la démonstration de ses attaques en boucle sur un mannequin (tir, combo léger, coup lourd, arme 2, spéciale).
- **Musique de combat** : « Techno Rave Moment » est maintenant la seule musique des combats.
- **Poses** : à l'arrêt, les mechas se tiennent presque droits et, hors combat (hangar, menus), ils baissent leurs armes. En glissant, ils s'accroupissent et plient les jambes vers où ils filent.

## Version 1.36

- **Nouvelle musique de combat** (« Techno Rave Moment ») : 4 musiques de combat qui tournent d'un match à l'autre.

## Version 1.35

- **PV qui ne baissaient pas** : le Blade et le Ronin se régénéraient de 30 PV par seconde et volaient 30 % des dégâts au corps à corps, ce qui annulait presque tous les coups. Régénération ramenée à 8 PV/s, seulement après 5 s sans être touché, et vol de vie à 8 %.
- **Effets des capacités refaits** : colonne de lumière, onde au sol, anneaux et spirale de particules au déclenchement, avec une touche propre à chaque classe. Faisceau de visée venu du ciel pour les frappes à distance (Lancer, Warden, Artillery), croissant de lame pour l'iaï du Ronin, arcs électriques, dôme de la Forteresse, onde géante du Titan.
- **Aura** au pied du mecha tant qu'un bonus est actif (Berserk, Sacrifice, Surcharge, Tempête, Forteresse, lance-flammes). Rien pour le Spectre camouflé.

## Version 1.34

- **Corps à corps sans limite** : le combo enchaîne 1, 2, 3, 1, 2, 3… tant que tu frappes. **Seule une parade l'arrête** : elle reste possible même sonné, le dash ne libère plus. Le 3e coup ne projette plus la cible au loin.
- **Encore plus vite** : vitesse au sol +62 % et dash +56 % par rapport aux valeurs d'origine.
- **Chaleur** : dash 36 et parade 22 (au lieu de 26 et 14). La surchauffe dure 2,2 s et ralentit le mecha à 45 % de sa vitesse.
- **HUD plus compact** (réduit à 78 % autour de chaque coin). Le pourcentage du CHASSIS suit maintenant ce qui tue vraiment : le blindage ou le torse, le plus bas des deux.
- **Hangar** : les mechas se tiennent en garde de combat (jambes écartées et fléchies, buste penché et tourné, bras libre levé).
- **Manette** : seul sur ton PC (solo, en ligne), tu joues avec n'importe quelle manette, même si Steam la remplace par une manette virtuelle en rejoignant une partie.
- **Liste d'amis Steam** : défilement à la molette ou à la croix, avec une barre et un compteur.

## Version 1.33

- **Encore plus vite** : vitesse au sol +47 % et dash +42 % par rapport aux valeurs d'origine.
- **Menu pause et titre à la manette** : la croix fonctionne même si la souris (cachée) est restée au-dessus de la liste. Avant, elle reprenait la sélection à chaque image.

## Version 1.32 : HUD

- **Schéma du châssis** en bas à gauche, au-dessus de la chaleur : tête, torse, bras, réacteur et jambes de ton mecha (jamais celui de l'ennemi). Chaque pièce se vide et passe de la couleur du HUD au jaune puis au rouge selon ses dégâts, clignote quand elle va lâcher, et est barrée en rouge quand elle est arrachée. Blindage total en %.
- **Boussole et radar retirés** ; la colonne des capacités remonte en haut à droite. Le chrono et la flèche vers l'ennemi hors champ restent.

## Version 1.31 : plus vite

- **Vitesse au sol +30 %**, **dash +22 %**, accélération au sol +50 % et en l'air +40 % : les mechas démarrent, tournent et freinent beaucoup plus sec.
- **Sauts plus rapides** : gravité +25 % et impulsion de saut +12 %, donc même hauteur mais montée et retombée plus vives.
- **Corps à corps** : plus de coup à travers un mur ou un pilier (le décor entre l'attaquant et la cible bloque le coup).

## Version 1.30

- **Time to kill plus long** : tous les mechas ont 50 % de blindage en plus (réglage unique `TTK` dans `scripts/mech_data.gd`).
- **HUD façon instrument de bord** : plaques de blindage à coins coupés (rivets, liseré, lignes de balayage), jauges segmentées en biseau, radar dans une lunette octogonale graduée, grosses équerres aux coins de l'écran et graduations sur les bords.
- **Manettes** : Steam ne démarre plus au lancement du jeu mais au menu MULTIJOUEUR. Démarré au lancement, Steam Input pouvait prendre les manettes avec le profil de Spacewar.

## Version 1.29 : menus à la manette

- Dans le hangar (solo et en ligne), le menu en ligne, les commandes, les défis, la fin de match et la liste d'amis Steam, **la croix ou le stick gauche déplace un cadre orange de bouton en bouton**, **A valide**, **B revient**. Plus besoin de viser avec le pointeur au stick droit (il reste disponible).
- Au hangar, le cadre part de ta classe actuelle ; START lance toujours le combat.
- Le titre, les options et la pause gardent leur liste (haut/bas pour choisir, gauche/droite pour régler). En écran scindé, chaque manette garde sa liste de classes.

## Version 1.28 : invitations Steam

- Steam démarre maintenant **au lancement du jeu** (avant l'affichage), ce dont l'overlay Steam a besoin pour s'accrocher.
- **INVITER DES AMIS STEAM** ouvre aussi une **liste de tes amis Steam en ligne dans le jeu** : un clic sur un ami lui envoie l'invitation, même si l'overlay Steam ne s'ouvre pas.

## Version 1.27

- **Spectre** : camouflage de 8 s au lieu de 5.
- **Hangar à 3, 4 ou 5 mechas** : les stats (blindage, vitesse, mêlée, tir) s'affichent aussi sous chaque mecha.

## Version 1.26 : impacts

- **Chaque coup qui porte** (tir ou corps à corps) : gerbe d'étincelles, éclats de blindage de la couleur du mecha touché, traits de choc en éventail, flash, fumée, secousse et coup de caméra dans le sens du coup. Anneau de choc pour les coups de mêlée et les coups lourds.
- **Gros calibres** (40 dégâts ou plus) : court arrêt sur image à l'impact.
- **Tir** : étoile de bouche à quatre pointes et flash blanc, onde de choc pour les plus gros canons.
- **Menus** : le nom de la classe sélectionnée n'est plus flou (le contour noir n'est plus dessiné sur les textes sombres).

## Version 1.25 : équilibrage, arènes et armes

- **Équilibrage** : 3 simulations de 120 duels (chaque classe contre toutes les autres). Avant : de 13 % (Reaper) à 73 % (Hunter) de victoires. Les plus forts sont affaiblis (Hunter, Striker, Lancer, Scatter, Gunner, Blade), les plus faibles renforcés (Reaper, Hybrid, Ronin, Warden, Heavy, Artillery, Brawler).
- **Capacités** : Berserk du Reaper 7 s et seulement +10 % de dégâts reçus ; Surcharge du Hybrid 6,5 s ; Forteresse du Heavy 6 s et moins lente ; IEM du Striker 2,5 s au lieu de 3,5 ; recharge plus courte pour la réparation du Warden, le pas de l'ombre du Ronin et le lance-chaîne du Reaper ; drone du Hunter moins fort.
- **Arènes** : textures calées sur le monde (plus d'étirements ni de bandes sur les grands blocs), déformation PS1 dosée, vrai béton banché (joints, trous de banches, coulures). Plateformes portées par des longrines et des piliers qui plongent dans le vide, murs à pilastres, fentes d'aération et corniche, poutres en caisson, sommets de piliers avec feux de balisage au lieu de dalles lumineuses.
- **Armes** : épées avec garde, gorge, tranchant clair et pointe en biseau (espadon du Blade, estocs du Striker, épée du Hybrid) ; canons avec manchon ajouré et frein de bouche. Le **Lancer** n'a plus qu'une arme : un fusil de précision géant (crosse à l'épaule, lunette, chargeur, bipied, canon de 4 m), **tenu à deux mains** : la main gauche saisit la poignée avant en garde, en visée et au tir, et ne la lâche que pour frapper.

## Version 1.24 : Steam (Spacewar) jusqu'à 5 joueurs

- **Installation** : un seul fichier, `DEADFRAME.zip` (46 Mo). L'extraire, puis lancer `DEADFRAME/DEADFRAME.exe`. Le dossier contient aussi les deux dll Steam, `steam_appid.txt` (480) et la licence GodotSteam : les laisser à côté de l'exe.
- **Jouer** : Steam ouvert et connecté sur chaque PC. MULTIJOUEUR → « CREER UN SALON STEAM », puis « INVITER DES AMIS STEAM » (aussi depuis le hangar). Les amis acceptent l'invitation dans Steam. Jusqu'à 5 joueurs.
- Steam (app 480, Spacewar, gratuite pour tout compte Steam) ne démarre qu'à l'ouverture du menu MULTIJOUEUR : le solo et l'écran scindé n'en dépendent pas.
- Sans les fichiers Steam, le jeu marche comme avant (LAN, IP, Radmin).
- **Hangar** : la peinture, le numéro et les stickers se voient en direct sur le mecha.
- Extension GodotSteam 4.15 (licence MIT, voir `addons/godotsteam/license.txt`).

## Version 1.23 : « ATTENTE DE L'ADVERSAIRE » sans fin corrigé

- **Commandes compactes** : 32 octets par image au lieu d'environ 95, envoyées en paquets d'environ 1 Ko. Avant, chaque paquet faisait près de 4 Ko : un VPN comme Radmin les découpait et les perdait, et la partie attendait sans fin.
- **Délai calculé sur le pire ping** : l'hôte tient compte aussi du ping annoncé par chaque invité.
- **Garde-fou** : après 20 s sans aucune commande reçue, la partie s'arrête avec « LIAISON TROP INSTABLE » au lieu de rester bloquée.

## Version 1.22 : jusqu'à 5 mechas

- **En ligne à 5** (IP, LAN, Radmin) : un hôte et jusqu'à 4 invités, chacun pour soi.
- **Solo à 5** : toi contre 4 IA (MECHAS : 5 dans le hangar).
- L'écran scindé reste limité à 4 joueurs. Le mode 2 contre 2 ne concerne que les parties à 4.
- 5e couleur (jaune) et un 5e point d'apparition sûr sur chaque arène.

## Version 1.21

- **L'hôte ne se ferme plus** quand un invité est refusé (mauvaise version, partie pleine) ou quitte le hangar : le joueur est simplement retiré et les autres renumérotés. Seul un départ pendant un match arrête la partie.
- L'invité refusé voit la raison (par exemple « VERSIONS DIFFERENTES »).

## Version 1.20

- **Plantage en LAN corrigé** : quand un joueur se connectait ou partait, la connexion était fermée en pleine lecture réseau.
- **Ping accepté jusqu'à 999 ms**, même à 4 joueurs.

## Version 1.19 : jeu en ligne avec un gros ping

- **Ping élevé (VPN type Radmin)** : le délai d'entrée s'adapte au ping (jusqu'à 999 ms de ping, même à 4 joueurs) au lieu de 9 images. À 800 ms de ping, la partie tournait au ralenti (16 % de la vitesse) ; elle tourne maintenant à vitesse normale, au prix d'environ 0,45 s de retard sur les commandes.
- À 3 ou 4 joueurs, le délai tient compte du joueur le plus loin (et du passage par l'hôte).
- **Hangar à la manette** : la croix navigue dans les deux colonnes de classes (haut/bas dans la colonne, gauche/droite pour changer de colonne).
- Connexion plus tolérante : 15 s de silence avant « CONNEXION PERDUE » (au lieu de 6), 20 s pour joindre l'hôte, et les gels de chargement ne comptent plus.

## Version 1.18 : parade lisible

- **Alerte de coup** : quand un ennemi tout proche arme un coup, un losange rouge « ! » apparaît au-dessus du réticule ; il devient blanc au moment de parer.
- **Nouvelle parade** : bras croisés en X levés d'un coup sec, châssis ramassé, et un **bouclier lumineux** devant le mecha (cadre et X blanc éclatant pendant la fenêtre parfaite, ambre ensuite quand on tient la garde).
- **Tête détruite** : plus aucun verrouillage possible (et un verrouillage en cours saute).
- **Striker 100 % corps à corps** : plus d'arme à feu. TIR donne un estoc rapide qui fonce sur l'adversaire (lame d'acier sur l'avant-bras droit). Coups plus rapides et plus forts, élan plus long, un peu plus solide.

## Version 1.17

- **Camouflage du Spectre total** : invisible pour les autres joueurs (écran scindé comme en ligne), seul son pilote le voit. Ni verrouillage, ni élan automatique des coups de mêlée vers lui, ni crochets de visée, ni point sur le radar, ni poussière de propulseurs. Frapper fait toujours tomber le camouflage.

## Version 1.16

- **Menu pause complet** (ÉCHAP / START en partie) : REPRENDRE, CHANGER DE MECHA (retour au hangar), OPTIONS et COMMANDES (on règle et on revient dans la partie), QUITTER AU MENU. Clavier, souris ou manette.

## Version 1.15

- **CHANGER DE MECHA** en fin de match : retour direct au hangar (mêmes joueurs, arène et réglages), sans repasser par le menu.
- **Hangar** : changer de classe ne remplace que son propre mecha ; celui de l'adversaire continue de tourner sans bouger.

## Version 1.14 : ressenti du combat

- **Impact** : chaque coup qui porte donne un coup de caméra dans son sens, arrache des plaques de blindage, et l'attaquant encaisse aussi (à-coup des articulations).
- **Réactivité** : un coup léger ou lourd appuyé un peu trop tôt (fin de dash, fin de coup, récupération) n'est plus perdu, il part dès que possible (0,2 s de mémoire).
- **Violence** : la parade parfaite fait claquer les blindages (gerbe d'étincelles, gros tremblement, le défenseur glisse en arrière, l'attaquant est secoué) ; la garde simple fait reculer et étinceler.
- **Fluidité** : une fois le coup léger parti, on peut l'interrompre par une parade, un coup lourd ou un saut ; un coup lourd réussi s'annule en dash ou en parade ; on riposte directement depuis la garde tenue.
- **Lisibilité** : le coup léger s'annonce par un reflet blanc sur l'arme, le coup lourd par une lueur rouge, un anneau au sol et un grondement pendant l'armement.

## Version 1.13 : menus

- **Menu principal façon « SYSTEME »** : liste numérotée à gauche, fiche de l'entrée choisie à droite (ce qu'elle fait), état du poste (version, manettes branchées, stickers, arènes), bandeau du bas avec les boutons de la manette.
- **Écran COMMANDES refait** : un onglet par commande (J1 clavier + souris, J2 clavier droit, manettes 1 à 4), listes aérées, et **une manette dessinée** (symboles PlayStation ou lettres Xbox selon la manette branchée) où chaque bouton est relié à son action. Un clic sur un bouton de la manette ou sur une action, puis la nouvelle touche, pour la changer. Gauche / droite pour changer d'onglet.

## Version 1.12 : cartes pensées pour le gameplay

Trois nouvelles arènes au-dessus du vide (une chute = mecha détruit), réglées sur les distances du jeu (saut + dash ≈ 14 m, course murale ≈ 1,6 s) :

- **LA FOSSE** : anneau de béton autour d'un puits sans fond. Le centre (plateforme du treuil, plus haute) ne s'atteint que par 4 tremplins ou par 4 murs de course tendus au-dessus du vide. Tours d'angle avec rampe pour tirer de haut, couverts bas contre les tirs tendus (les mortiers passent au-dessus), bord extérieur ouvert par endroits pour pousser l'adversaire dans le vide.
- **ÉCHANGEUR** : trois niveaux. En bas un tunnel étroit pour le corps à corps, à 4 m deux longues voies latérales pour le tir, à 10 m deux perchoirs aux extrémités pour l'artillerie. Rampes et tremplins entre les niveaux, murs de course au-dessus des trous.
- **ÎLOTS** : îles suspendues à des hauteurs différentes, reliées par des poutres étroites. Îles hautes à l'est et à l'ouest, petites îles d'angle avec tremplins, murs de course en biais entre les îles. Une charge ou un coup lourd sur une poutre envoie l'adversaire dans le vide.

## Version 1.11

- **Choix de la commande par joueur** dans le hangar (écran scindé ou solo) : clic sur « J1 : CLAVIER + SOURIS > » pour passer à CLAVIER DROIT, MANETTE 1, MANETTE 2… Le joueur 1 peut donc jouer à la manette. Si la commande choisie est déjà prise, les deux joueurs l'échangent. Sans choix, l'attribution automatique d'avant reste.

## Version 1.10

- **Plus d'animation de marche** : les mechas flottent. Jambes groupées et légèrement fléchies qui traînent vers l'arrière avec la vitesse, châssis à un demi-mètre du sol avec un lent balancement.
- **Recul dans l'axe** : au tir, le bras-canon ne se relève plus, il part en arrière d'un coup sec puis revient (plus fort pour les gros calibres).
- **Rechargement parfait avec R2** : le R2 qui recharge ne tire plus ; le tir reprend quand on relâche puis réappuie.
- **Souris masquée à la manette** : dès qu'on touche la manette, le curseur disparaît ; il revient quand on bouge vraiment la souris ou qu'on clique.

## Version 1.9

- **Rechargement parfait avec la touche de tir** : quand le chargeur se vide, la barre de rechargement apparaît ; relâche TIR (R2 / clic gauche) puis réappuie quand le curseur est dans la zone claire. Ça marche aussi avec RECHARGER, comme avant. Rechargement instantané, +25 % de dégâts sur le chargeur, et le tir repart aussitôt.
- **3 musiques de combat** en rotation d'un match à l'autre : « Aggressive Techno », « Short 22 » et le retour de « Vampire Night ».

## Version 1.8

- **Icône du jeu** : tête de mecha jaune à rayures noires et trois yeux rouges, en gros pixels. Elle apparaît sur l'exe, dans la barre des tâches et sur la fenêtre. Après un export, `python3 tools/patch_exe_icon.py export/DEADFRAME.exe icon.png` la pose dans l'exe sans rcedit.
- **Grappin bien visible** : une vraie chaîne à maillons (acier clair et jaune de sécurité) relie le bras au crochet pendant tout le vol, puis reste tendue jusqu'à l'ennemi pendant qu'il est tiré. Crochet plus gros, à trois griffes. Même chaîne pour le lance-chaîne du Reaper et les harpons du Scatter.
- **Désynchronisation en ligne corrigée** : quand un mecha explosait, ses bras tombaient à des endroits légèrement différents d'un écran à l'autre (hasard non partagé), puis tout divergeait si quelqu'un les ramassait. Les objets détruits ne peuvent plus agir pendant les images où la machine rame. Vérifié par 8 rejeux avec des ralentissements forcés.

## Version 1.7

- **Grosses douilles à chaque tir** : une douille de 30 à 70 mm (selon le recul de l'arme) jaillit de la culasse avec un filet de fumée et tinte au sol une demi-seconde plus tard. Cartouches rouges pour le canon à pompe du Brawler.
- **Plus aucune arme à énergie**, uniquement des cartouches et des obus :
  - **Scatter** (ex-Tesla) : fusil à pompe automatique (7 chevrotines), **Harpons** à câble qui ramènent les ennemis proches, spéciale **Mitraille** (mitrailleuses d'épaule automatiques).
  - **Warden** : obusier incendiaire au lieu du lance-plasma ; spéciale **Pluie d'obus**.
  - **Lancer** : canon antichar (la culasse se verrouille pendant la charge) ; spéciale **Obus de 155** qui tombe du ciel.
  - **Hybrid** : **Tir perforant** au lieu du tir rail. Le Striker n'a plus de grésillement électrique.
- **Animation de rechargement** en 4 temps : le bras-canon bascule et s'ouvre, le chargeur vide tombe, l'autre bras engage le nouveau, la culasse claque. La durée du rechargement ne change pas.
- Correctif : le bras arraché part d'une position calculée par la simulation (avant, il dépendait de l'animation).

## Version 1.6

- **Objectif et durée réglables** dans le hangar (en bas à droite, l'hôte choisit en ligne) :
  - OBJECTIF : 2, 3 ou 5 manches, ou **5 à 30 kills** (le mecha détruit réapparaît au bout de 3 s, loin de ses ennemis) ;
  - TEMPS : illimité, 2, 3, 5, 8, 10 ou 15 minutes, avec chrono en haut de l'écran. À la fin du temps, le meilleur score gagne.
- **Stand de tir** (menu principal) : sur le pont, trois cibles à 18, 35 et 60 m, la dernière se déplace. Compteur de dégâts, DPS sur 5 s, dernier coup, distance et cibles détruites. Les cibles détruites reviennent.
- **Effets** : explosions refaites (boule de feu, colonne de fumée, éclats, poussière), éclairs d'impact plus petits pour que la mêlée reste lisible.

## Version 1.5

- **3 nouvelles arènes**, à choisir dans le hangar (en bas à gauche) : **Pont suspendu** et **Toit 404** (tomber dans le vide = mecha détruit), **Hangar 9** (étroit, passerelles). La Fonderie 7 reste.
- **2 contre 2** : à 4 mechas, bouton MODE en bas à droite du hangar (J1 + J3 contre J2 + J4), en écran scindé comme en ligne. Pas de tir ami.
- **Classement de fin de match** : destructions, pièces arrachées, parades parfaites, exécutions, dégâts, et un titre par joueur (Prédateur, Boucher, Mur, Bourreau, Artilleur, Fantôme, Ferraille).
- **Carcasses** : un mecha détruit laisse son épave dans l'arène jusqu'à la fin de la manche ; elle sert de couvert.
- **Peinture** : sous le mecha dans le hangar, choisir la peinture, le numéro et **3 stickers** (torse, épaule, jambe). Les autres joueurs les voient en ligne.
- **Défis et stickers** : 12 défis (premier sang, 25 destructions, 30 pièces arrachées, 40 tirs à la tête, achever en glissade, en course murale, en plein vol, 20 parades parfaites, 5 exécutions, manches sans perdre de pièce, 10 victoires, 20 000 dégâts). Chacun débloque un sticker. Progression dans le menu **DEFIS**.
- **Tutoriel** (menu principal) : 10 étapes en 2 minutes environ, avec les touches affichées.
- **Menus à la manette** : le stick droit déplace un pointeur, A clique ; la croix marche toujours.
- **Effets de tir** : boule de feu en cône à la bouche du canon, fumée noire qui traîne, poussière soulevée au sol.

## Version 1.4

- **En ligne jusqu'à 4 joueurs** (chacun pour soi) : l'hôte clique HEBERGER, jusqu'à 3 joueurs le rejoignent (LAN ou IP). Le match se lance quand tout le monde est PRET. Une partie en cours refuse les nouveaux venus.
- **Manettes dans COMMANDES** : onglets M1 à M4 (manette 1 = joueur 1, etc.). Clic sur une action, puis le bouton voulu sur cette manette (gâchettes comprises). Échap annule, Retour arrière retire le bouton. Réglages sauvegardés par manette.

## Version 1.3

- **Plus nerveux** : vitesse au sol +20 %, dash +15 %, saut +6 %, accélérations plus fortes.
- **Course sur les murs** : en l'air, collé à un mur en allant vite, le mecha court dessus (jusqu'à 1,6 s). Sauter depuis le mur garde l'élan. Nouveaux murs de course dans l'arène (bande lumineuse bleue) : couloirs autour du creuset, grandes dalles vers les départs, murs près des tours.
- **Mêlée d'arme lourde** : l'arme se lève haut avant d'être abattue en diagonale, le coup balaie large (devant et sur les côtés) avec une nappe de lumière épaisse, gel d'image plus long, choc sourd, gerbes d'étincelles et poussière. Le coup final fait encore plus mal.

## Version 1.2

- **Fin de la jauge d'énergie : place à la chaleur.** Dash, propulseurs, parade, spéciale et armes 2 chauffent le mecha. La barre CHALEUR (en bas à gauche) se remplit et refroidit vite au sol. À 100, **surchauffe** (1,6 s) : plus de dash, propulseurs, parade ni spéciale, mecha ralenti ; le réacteur dorsal sort du dos, rouge incandescent, et fume. On peut toujours tirer et frapper.
- **Rechargement actif** : pendant le rechargement, appuyez sur RECHARGER (T / croix haut) quand le curseur est dans la zone claire : rechargement instantané et chargeur **+25 % de dégâts**. Raté : la culasse s'enraye (+0,7 s).
- **Bras à ramasser** : un bras arraché tombe au sol 10 s (lueur jaune). Son propriétaire le **remonte** en passant dessus (40 % de résistance). Un adversaire le **ramasse** et le **lance** avec ARME 2.
- **Exécution** : face à un mecha sans jambes, un coup lourd à moins de 4,5 m déclenche une exécution (caméra cinématique, deux coups, puis le torse explose).

## Version 1.1

- **16e classe : Spectre** (infiltrateur) : fusil à rafale, fumigène qui brouille la visée des ennemis, Camouflage (5 s quasi invisible, premier coup +50 %).
- Correctifs : l'IA du Lancer garde sa charge jusqu'au tir, l'arc du Tesla est visible même hors de portée.
- Équilibrage des 16 classes d'après 120 matchs simulés.

## Version 1.0

- **15 classes** : 8 nouvelles, chacune avec sa propre arme, son arme 2 et sa spéciale.
  - **Reaper** : mitrailleuse rotative, lance-chaîne (se tire jusqu'à la cible), Berserk.
  - **Lancer** : canon à charge (garder TIR), téléportation, Frappe orbitale.
  - **Hunter** : missiles guidés, drone d'attaque, Essaim de 3 drones.
  - **Tesla** : arc électrique à courte portée, champ magnétique qui attire, Tempête.
  - **Breacher** : canon flak, bouclier déployé de face, Nova (explosion autour de soi).
  - **Warden** : lance-plasma qui empêche d'esquiver, réparation, Pluie de plasma.
  - **Ronin** : lames de jet, pas de l'ombre (surgit dans le dos), Iaï.
  - **Titan** : cloueuse lourde, saut écrasant, Séisme.
- **Saut** : le mecha s'écrase, puis les réacteurs le poussent (flammes, anneau de poussière).
- Arène en béton brut en ruine au fond d'une méga-structure.
- Équilibrage : Artillery renforcée, Brawler un peu affaibli.

## Version 0.9

- Menu principal : SOLO, ECRAN SCINDE (choix 2, 3 ou 4 joueurs), MULTIJOUEUR, OPTIONS, COMMANDES. Menus animés (volet qui s'ouvre, rayures de danger qui défilent).
- Mechas façon machines de guerre : épaulières anguleuses, sac de propulseurs, trappe de cockpit, prises d'air. Le Striker a des jambes inversées.
- Tous les mechas flottent sur des patins de propulsion au lieu de marcher.
- Blade : nouveau châssis mécanique de duelliste (plus d'organique).
- Bandeaux de manche et de victoire refaits dans le style du jeu.
- Hangar simplifié : un rôle, quatre jauges, arme 2 et spéciale.
- Options : volume général, musique et effets réglables séparément.
- Musiques : une pour le menu, deux en alternance pour les combats.
