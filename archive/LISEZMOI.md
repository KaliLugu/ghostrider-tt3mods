# Mod « GhostRider »

Une autoroute **2 × 3 voies** de 18,9 km, de nuit, dans le sud et l'est de l'île, sur la
course **Clypse – section 1** (13,9 km) : campagne en herbe, viaduc, tunnel, villes, ponts, 528 lampadaires, glissières et terre-plein en béton, trafic
dans les deux sens, phare sur les GSX-R, pilotes des GSX-R en cuir noir (casque et visière
noirs), compteur des GSX-R façon **GSX-R1000 K8** (cadran à aiguille, écran LCD,
témoin de point mort), livrée noire des GSX-R, **+50 ch** sur les GSX-R (réglable). La livrée de `black_gsxr` est incluse : inutile
d'installer ce mod à part.

Mod de référence du **format 2** ([docs/format-mod.md](../../../../docs/format-mod.md),
[docs/modloader.md](../../../../docs/modloader.md)) : ce dossier est exactement le contenu de
l'archive `ghostrider-1.2.0.zip`.

## Contenu

```
ghostrider/
├── mod.toml               manifeste : options, [jeu], [dll]
├── LISEZMOI.md
├── icone.png              256 × 256
├── banniere.png           1280 × 320
├── setup.lua              installer : jour ou nuit, livrée, phare, pilotes noirs, puissance (pas de demarrer)
├── lua/ppf.lua            ajout d'un acteur enfant dans un prefab .PPF
├── lua/ptx.lua            remplissage d'une texture PTX DXT1 zone par zone (livrée, pilotes noirs)
├── donnees/
│   ├── phare.xml          acteur « Phare » ({uid}, {intensite}, {portee} remplacés)
│   ├── axe.bin            axe de l'autoroute, lu par trafic.dll
│   └── IOM_SNAEFELL_JOUR.PLM  PLM principal sans la nuit (option `nuit` décochée)
├── fichiers/COMMON/          compteur K8 : mise en page (UIBK), échelle du compte-tours (COCKPITAPL.CFG)
├── fichiers/WIN32/
│   ├── LEVELS/IOM_SNAEFELL/…/*.PLM (2)       nuit, tracé, décor, véhicules, leurs boîtes de collision et lumières
│   ├── PACLOG/LEVELS/IOM_SNAEFELL/…/*.PACLOG  ressources ajoutées
│   ├── GRAPH/…                                viaduc, lampadaires, véhicules (P3D, PSI, PMA, PTX)
│   ├── GRAPH/VEHICLES/…                       compteur K8 : écran des GSX-R (SZK002/004/005.P3D), son matériau
│   └── GUI/TEXTURES/…                         compteur K8 : atlas Suzuki, masques de l'aiguille
└── natif/trafic.dll       fait rouler les véhicules, leurs lumières et boîtes de collision, touche F7 (ABI ttml)
```

## Ce que montre chaque partie

| Partie | Usage du format |
|---|---|
| `fichiers/` | décor et circuit : fichiers propres au mod, remplacés en entier |
| `fichiers/` (compteur) | compteur K8 repris tel quel du mod `compteur_gsxr_k8` (version 9) : toujours installé, pas d'option (`fichiers/` est posé avant `setup.lua`) |
| `installer` + `lua/` + `donnees/phare.xml` | les `.PPF` des GSX-R ne sont pas remplacés : `ttm.fichiers.modifier` y insère l'acteur « Phare ». Un autre mod peut modifier les mêmes fichiers. Avec les valeurs par défaut, le résultat est identique, à l'octet près, aux `.PPF` du mod `autoroute` |
| `[options]` | nuit (oui/non), livrée (oui/non, couleur), phare (oui/non, intensité, portée), pilotes noirs (oui/non, couleur du cuir, du casque), puissance ajoutée aux GSX-R (0 à 80 ch, 50 par défaut), vitesse de chaque voie, densité du trafic, trafic au départ, touche |
| `natif/trafic.dll` | ABI `ttml` : événement `image`, options lues par `api->option`, axe lu dans `donnees/`, touche `touche_trafic` (F7) et durée des images (horloge de Windows) gérées par la DLL ; `basculer` et `actif` exposées à Lua |
| `installer` + `lua/ptx.lua` (pilotes) | les textures `RIDER006`, `014`, `018`, `054`, `057` `_D` sont recalculées depuis `ttm.fichiers.origine` et remplacées par `ttm.fichiers.ecrire` (repris du mod `black_rider`) : rien à livrer, 28 Mo évités |
| `installer` + `lua/ptx.lua` (livrée) | `FAIRBODY_D.PTX` des cinq GSX-R recalculée depuis `ttm.fichiers.origine` et remplacée par `ttm.fichiers.ecrire` (repris du mod `black_gsxr`) |
| `installer` (puissance) | `GSXR1000R.DYN` (partagé par les cinq GSX-R) modifié par `ttm.fichiers.modifier` : seul `Engine Peak torque` est multiplié (117,6 → 147,2 Nm pour +50 ch, ~199 → ~249 ch). Courbe, régime max, boîte et aides du jeu inchangés. **Pas encore testé en jeu** |
| pas de `demarrer` | tout ce qui tourne en jeu est dans la DLL : le mod ne dépend que de la partie native du modloader |
| `[jeu] builds` | la DLL lit la table des acteurs à une adresse fixe : seul ce build de `TT3.exe` est accepté |
| `[dll] modifiees = []` | aucun octet d'un module existant n'est modifié : la DLL ne fait qu'appeler des fonctions exportées du jeu |
| `dependances`, `incompatibles` | aucune dépendance ; `autoroute` et `ligne_droite` posent les mêmes fichiers ; `black_rider` écrit les mêmes textures de pilote ; `compteur_gsxr_k8` est déjà inclus ; `black_gsxr`, `gsxr_noir` et `texture_gsxr_rouge` écrivent les mêmes textures de carénage |

Pas de `fichiers/RACINE/` ni de `ttm.reglages` : le mod n'a rien à poser à côté de `TT3.exe`
et ne touche pas aux réglages du moteur.

## Avant d'installer

Retirer les mods `compteur_gsxr_k8` et `black_gsxr` s'ils sont installés : ghostrider contient les
mêmes fichiers et la même livrée (déclarés incompatibles).

## Y accéder

Lancer **Clypse – section 1**, seul (contre-la-montre), n'importe quelle condition (toutes
réglées en nuit). Départ sur l'aire de repos (s = 4 010 m, à 18 m à gauche de l'axe) : on
prend la bretelle d'insertion et on rejoint la voie lente entre s = 4 150 et 4 374 m, au milieu
du trafic. La ligne de départ est sur l'aire, juste devant la moto : course de 13,9 km jusqu'à l'arrivée. **F7** arrête ou
relance le trafic.

## Le parcours (version 1.2.0)

| Abscisse | Décor |
|---|---|
| 3 700 – 4 060 m | station-service du sens inverse, à droite |
| 4 010 m | départ sur l'aire de repos, bretelle |
| 4 440 – 4 840 m | tranchée dans la roche |
| 4 900 – 7 300 m | première ville (34 immeubles aux fenêtres éclairées), portiques |
| 6 600 – 6 780 m | passage couvert, plafonniers orange |
| 7 600 – 8 400 m | zone industrielle (déjà là en v17) |
| 8 500 – 9 900 m | quelques tours, portiques |
| 9 450 – 9 750 m | chantier de nuit sur l'accotement du sens inverse |
| 10 000 – 10 600 m | **viaduc** au-dessus d'une vallée et de son lac |
| 11 310 – 11 560 m | murs de soutènement en béton qui montent |
| 11 560 – 13 130 m | **tunnel sous une montagne** : caisson éclairé en orange, voûte en roche au néon, grotte bleue qui s'élargit (12 250 – 12 480 m), façade à deux ouvertures rondes, fin de la voûte |
| 13 130 – 13 380 m | murs de brique qui redescendent, éclairage orange ensuite |
| 13 820 – 13 940 m | second passage couvert, dans une tranchée (13 700 – 14 120 m) |
| 14 150 – 17 800 m | grande ville (64 immeubles), 3 ponts au-dessus, portiques ; château à gauche vers 15 200 m |
| 17 644 – 17 884 m | 5 arches blanches avant l'arrivée |
| 17 900 m | arrivée (11 331 m jusqu'à la v17) |

Depuis la 1.2.0, l'autoroute ne survole plus l'île à 50-140 m : un sol en herbe la borde sur toute sa
longueur. On trouve successivement un accotement, un fossé à 22 m de l'axe, des champs légèrement vallonnés
jusqu'à 200 m, puis un talus qui rejoint le relief de l'île à 700 m. Des rampes de terre montent aux ponts.
Les bâtiments, la zone industrielle et les piles des ponts sont posés sur ce sol. Ce sol n'a **pas de collision** :
la moto qui sort de la chaussée passe au travers, comme avant dans le vide.

La campagne compte :
- 21 km de **haies bocagères** perpendiculaires et parallèles à l'autoroute, avec des bosses en guise d'arbres ;
- 17 **hameaux** et 18 **fermes** entre 240 et 600 m de l'axe, soit 113 maisons et hangars, avec environ 400
  fenêtres allumées et un éclairage de rue ;
- 19 **éoliennes** de 117 m en 4 parcs, avec un feu rouge sur la nacelle ;
- 5 **routes secondaires** qui passent sur les ponts, descendent leurs rampes et finissent dans un hameau,
  éclairées au sodium, avec des panneaux de sortie bleus 1 000 et 500 m avant ;
- une **ligne à haute tension** de 23 pylônes en treillis (feu rouge au sommet), qui traverse l'autoroute vers 7 100 m ;
- une **clôture d'emprise** à 27 m de l'axe, des **bosquets** sur les talus et au pied des rampes ;
- des **champs labourés** (un sur trois) et de la **roche** sur les pentes de plus de 37° ;
- 3 **tranchées** où l'autoroute passe entre deux parois de roche ;
- un **lac** au fond de la vallée, sous le viaduc (matériau d'eau des rivières du jeu) ;
- une **station-service** éclairée côté sens inverse, en face de l'aire ;
- un **chantier de nuit** sur l'accotement du sens inverse : cônes, balises, camion à flèche lumineuse, tour d'éclairage ;
- des **panneaux à messages variables** (lettres orange) sur un portique sur deux ;
- un **château** éclairé sur le talus, à gauche vers 15 200 m.

Tout se règle dans `sources/route/Zones.pm`.

Repris d'un modèle 3D de référence, en miroir : on roule à gauche. La seconde ouverture ronde donne sur une
bretelle décorative, fermée par la glissière. Les textes des panneaux sont des barres neutres.

## État

Version publiée : **1.1.0**. Les numéros v4 à v19 ci-dessous sont ceux des constructions locales ; la 1.1.0
correspond à la v19. Le sol de terre de la 1.2.0 (v24) n'a **pas encore été vu en jeu**. L'option `nuit` (décochée : jour) n'a pas encore été essayée non plus : elle remplace le PLM principal par `donnees/IOM_SNAEFELL_JOUR.PLM`, identique à celui de la nuit sauf les 297 réglages d'heure, remis aux valeurs du jeu. Les lampadaires, fenêtres et néons restent allumés le jour.

- Autoroute, lumières, phare, course jusqu'à l'arrivée : **testés en jeu** (mod `autoroute`).
- Trafic : **vu en jeu en v3**, mais il avançait par sauts : la scène du circuit est « statique »
  et le moteur ne recalcule sa position affichée qu'au décalage de l'origine du monde. En v4, la
  DLL recalcule elle-même les matrices des véhicules à chaque image (**pas encore vu en jeu**).
  Dans le journal du modloader, attendu : « trafic: pret ; points de l'axe = … », puis
  « acteurs du trafic trouves = 222 », et pas de ligne « trafic: parent tourne… ».
- v5 : le trafic roulait environ 2,3 fois trop vite (≈300 km/h au lieu de 130) avec la durée
  d'image du modloader ; la DLL mesure désormais le temps elle-même. F7 est lu par la DLL
  (journal : « trafic: arrete » / « trafic: en marche »).
- v6 : en v5, après un moment, les véhicules disparaissaient quand on s'en approchait et leurs
  feux ne les suivaient plus. Les acteurs `Trafic_*` sont « Static » dans le PLM : le moteur
  garde leur visibilité à la place d'origine. La DLL les passe en mobiles
  (`Actor::SetStaticProperty`), et la position ne dépend plus que de l'horloge globale (un
  acteur recréé reste aligné sur ses feux). Journal attendu : « trafic: acteurs passes de
  statiques a mobiles = 222 ». Pas encore vu en jeu.
- v7 (**pas encore vu en jeu**), ajouts au trafic d'`autoroute` (`../sources/trafic_plus.pl`) :
  - **collision** : une boîte par véhicule (`Trafic_…_C<avant>_<haut>`, RigidBody `Kinematic`,
    groupe 0 comme les glissières), dont la DLL replace le corps physique à chaque image
    (`Physics::Actor::MoveWorldMatrixDirectly`, c'est-à-dire `setGlobalPose` : la boîte est
    téléportée, la moto la heurte comme un mur mais n'est pas « percutée » avec élan) ;
  - **phares qui éclairent** : un projecteur par véhicule (`_P…`, blanc chaud, 60 m, cône de
    60°, 8° sous l'horizontale), qui suit le véhicule. En v22b-c du mod `autoroute`, des
    projecteurs fixes n'avaient pas donné de route visiblement éclairée ;
  - lumière rouge (`_Q…`, 12 m) qui éclaire la route derrière le véhicule.

  Journal attendu : « acteurs du trafic trouves = 444 » (222 + 74 boîtes + 148 lumières),
  « acteurs passes de statiques a mobiles = … », « boites de collision trouvees = 74 ». 529
  lumières dans la course au lieu de 381 : à surveiller (images par seconde).
- v8 (**pas encore vu en jeu**) : en v7, les feux arrière (verres ajoutés par `autoroute`, agrandis)
  restaient mal intégrés et peu visibles. Ils sont masqués ; ce sont les feux dessinés sur la
  carrosserie qui brillent (`../sources/feux_texture.pl`) : copies des matériaux des voitures
  (`GHR05A`, commun aux quatre voitures) et du camion (`GHRTRK1A`) avec un éclat
  (`EmissiveRangeMax1`, option `feux_eclat`, 150 par défaut), carte `_M` dont le bleu (canal
  d'éclat désigné par `MasksRatios`, hypothèse) ne reste qu'aux pixels rouges des feux arrière,
  rouge des feux avivé. Si rien ne brille : l'hypothèse sur le canal est fausse ; si tout le feu
  est une tache blanche : baisser `feux_eclat`.
- v9 (**pas encore vu en jeu**) : départ sur la bretelle d'insertion de l'aire
  (`../sources/bretelle.pl`). L'aire n'était qu'un décor : sol ajouté (183 boîtes de collision
  `Bretelle_Sol_*`), glissière gauche ouverte de s = 4 150 à 4 374 m (boîtes `Rail_G` enfoncées de
  50 m ; glissière et muret visibles enfoncés de 3 m dans `AUTOROUTE_T05.P3D`), positions de départ
  `StartPos_*` déplacées (la grille porte les tronçons de route et ne bouge pas). Départ arrêté :
  le jeu n'a pas de départ lancé. Vu en jeu : téléport et écran noir au feu vert (départ à 12 m du
  tracé de course, remise en piste coupée, voir `docs/edition-carte.md` de tt3-decomp).
- v10 (**pas encore vu en jeu**) : remise en piste remise ; le tracé de course (`Main_Clypse_*`,
  `AI_Clypse_*` et leurs `SplineCP`, dans `IOM_SNAEFELL.PLM`) est dévié de 12 m vers la gauche
  entre s = 3 800 et 4 374 m : il passe sous la position de départ puis suit la bretelle.
  Vu en jeu : aucun changement (téléport, écran noir, « wrong way ») : le jeu suit la progression
  depuis la ligne de départ, restée 2,1 km derrière.
- v11 (**pas encore vu en jeu**) : la course elle-même commence à la bretelle. Ligne de départ
  (`StartingGrid_Queue`, portique `StartLane Decorations`, caméras `GridAnimation_*`, repère
  `DistanceMarker`) déplacée de s = 1 913 à 4 018 m, 8 m devant la première position de départ ;
  tracé de course recalé le long de l'axe (comprimé de la ligne à l'arrivée, qui ne bouge pas :
  course de 7,3 km au lieu de 9,4) et dévié de 12 m à gauche par l'aire et la bretelle.
  Vu en jeu : fonctionne (départ sur l'aire, course jusqu'à l'arrivée).
- v12 (**pas encore vu en jeu**) : la bretelle ressemble à une entrée d'autoroute (marquage ajouté
  dans `AUTOROUTE_T05.P3D`) : voie de sortie de l'aire bordée de lignes continues, musoir hachuré,
  voie d'accélération de s = 4 210 à 4 300 m le long de la voie lente, séparée par une ligne
  d'insertion discontinue (3 m de trait, 3,5 m d'espace) qui remplace la ligne de bord, biseau jusqu'à
  4 374 m, triangle hachuré entre la bretelle et le bord de l'aire. Les trois lampadaires qui tombaient
  dans la voie d'accélération (et leur lumière) sont reculés de 4 m. Le tracé de course suit le milieu
  de la bretelle puis rejoint sa ligne 100 m après le biseau.
  Vu en jeu : marquage correct, mais les deux tabliers (autoroute, aire) semblaient séparés.
- v13 (**pas encore vu en jeu**) : jointure comblée (bande de bitume de 3 m, 1 cm sous la chaussée : les
  bords des deux tabliers s'effacent en transparence et plongeaient de 40 cm) ; glissières sur le bord
  extérieur de l'aire et du biseau (le tablier de l'aire n'avait pas de garde-corps) et entre le
  parking et la voie de sortie, avec leurs boîtes de collision (`Bretelle_Rail_*`) ; balise « keep
  left » au nez du musoir, panneau de direction et panneau des voies le long de la voie de sortie,
  trois lampadaires (et leur lumière) derrière la glissière de séparation. Modèles du jeu seulement.
- v14 (**pas encore vu en jeu**) : `trafic.dll` place les véhicules comme la DLL `dinput8.dll` du mod
  `autoroute`, dont le trafic roulait de façon fluide : position absolue (`SetPos`, `SetRotDeg`) et
  matrice monde écrite directement (`GraphNode::ForceWorldMatrix`), au lieu du recalcul des matrices
  du moteur (`GraphNodeChunkPool::Update`, décalage d'origine) et du passage en « mobile » des
  versions 4 à 13. Collisions, lumières qui suivent, options et touche F7 gardées. Journal attendu :
  « trafic: pret », « acteurs du trafic trouves = 444 », « boites de collision trouvees = 74 ».
- v15 (**pas encore vu en jeu**) : v14 vue en jeu sans changement. Les véhicules disparaissaient quand on
  s'en approchait loin de leur place d'origine : les acteurs `Trafic_*` sont « Static », le moteur ne
  recalcule jamais leur volume de visibilité (sphère et boîte monde du `BoundedVolume`) et élimine le
  véhicule du rendu selon sa place d'origine. La DLL écrit maintenant la matrice monde de tous les noeuds
  du véhicule et déplace leurs volumes avec eux. Journal attendu, en plus : « volumes de visibilite
  suivis = … » (au moins 222), puis des lignes « trafic: diag image … » (contrôle, 5 fois par course).
- v16 (**pas encore vu en jeu**) : en v15 le trafic ne bougeait plus. Les v14 et v15 plaçaient les véhicules en
  coordonnées absolues, sans tenir compte du décalage de l'origine du monde. Retour à la méthode de la v13
  (décalage de l'origine, recalcul des matrices par `GraphNodeChunkPool::Update`, acteurs passés en mobiles),
  avec en plus le déplacement des volumes de visibilité de la v15. Journal attendu : « acteurs du trafic
  trouves = 444 », « boites de collision trouvees = 74 », « volumes de visibilite suivis = … », lignes « diag ».
- v17 : **v16 vue en jeu, le trafic roule**. Les v14 à v16 n'avaient jamais tourné : Trophy Loader avait retiré
  `ttml/mods.txt` et `ttml/mods/ghostrider/`, et remis en `dinput8.dll` l'ancien proxy de multivue (203 776 octets)
  au lieu de ttml (56 320 octets). Vérifier la date de `ttml/ttml.log` (recréé à chaque lancement).
  Voitures toutes vertes depuis la v8 : vient des copies `GHR05A` / `GHRTRK1A` (vérifié en jeu : l'éclat à 0 ne
  change rien, les PSI repointés vers `CAR05A` / `TRUCK01A` corrigent). Copies, option `feux_eclat` et
  `feux_texture.pl` retirés ; les feux arrière dessinés ne brillent plus (lumière rouge `_Q` gardée).
  Option `densite` (0 à 200 %, 100 par défaut) : parc doublé par `../sources/densite.pl` (68 copies `Trafic_C` / `Trafic_D`
  à mi-chemin du véhicule suivant de la même voie, avec feux, boîte et lumières ; 142 véhicules, 852 acteurs).
  Tirage stable par véhicule (sens, départ, voie) : jusqu'à 100 %, part des 74 véhicules d'origine ; au-delà,
  part des copies en plus. Véhicules écartés : 5 km sous la route avec feux et boîte. 136 lumières de plus dans
  la course (cachées sous la route sauf au-delà de 100 %) : surveiller les images par seconde.
  Journal : « densite (%) = … », « acteurs du trafic trouves = 852 ».
- v18 (**pas encore vu en jeu**) : route prolongée de 12,3 à 18,9 km et décor inspiré d'un modèle 3D de référence
  (`../sources/route/`). Les 11 premiers km de l'axe ne changent pas ; ensuite la route part au nord au lieu
  de finir sur la côte est. 7 tronçons de plus (copies de l'ambulance, comme les véhicules), arrivée à 17 900 m
  (points du tracé de course espacés de 99 m au plus, contre 62 m), 115 véhicules (224 à 200 %), 681 lumières fixes au lieu de 384.
  Formes neuves écrites par `formes.pl`, matériau rocheux et 8 matériaux lumineux nouveaux.
  À regarder : tronçons après 12 300 m affichés ? images par seconde (tunnel, ville) ? éclat des néons, des arches
  et des fenêtres (réglé en tête de `formes.pl`) ? Journal attendu : « points de l'axe = 18906 »,
  « acteurs du trafic trouves = 1344 », « boites de collision trouvees = 224 ».
- v19 (**pas encore vue en jeu**) : v18 vue en jeu, la map marche. Les 5 arches bleues en plein air (9 962 à 10 202 m),
  absentes du modèle de référence, sont retirées avec leurs 10 lumières (671 lumières fixes) ; la grotte bleue du tunnel ne change pas.
- Compteur K8 : **testé en jeu** dans le mod `compteur_gsxr_k8` jusqu'à sa version 8 (mise en
  page, aiguille, témoin N, forme de l'écran) ; la version 9 ne fait que rendre le matériau
  d'écran d'origine. Détails et fabrication : `../../compteur_gsxr_k8/LISEZMOI.md`.
- `setup.lua` n'a été exécuté par aucun hôte : l'insertion du phare a été vérifiée par un
  script équivalent, pas en Lua. Pilotes noirs : même calcul que `black_rider`, vérifié par
  sa copie Perl (`../../black_rider/sources/fabriquer.pl`) ; pas encore vu en jeu.

Sources de la DLL et des images : `../sources/`.
