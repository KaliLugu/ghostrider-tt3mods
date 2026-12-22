# Sources du mod GhostRider

Ce qui sert à fabriquer `../archive/` sans en faire partie.

| Commande | Produit |
|---|---|
| `bash sources/tout.sh` | **tout** (v18) : route, décor, trafic, départ, densité, `axe.bin`, DLL (environ 2 min) |
| `bash trafic/construire.sh` | `../archive/natif/trafic.dll` (Rust, `rustup target add x86_64-pc-windows-msvc`, pas de compilateur C) |
| `perl images.pl` | `../archive/icone.png`, `../archive/banniere.png` |
| `perl sources/zipper.pl archive ghostrider-<version>.zip` (depuis la racine du dépôt) | archive importable dans le modloader |

Depuis la v18, la route n'est plus copiée d'`autoroute` : `route/` la construit (dossier temporaire), à partir
des fichiers du jeu et de l'axe d'`autoroute`, qui n'est jamais modifié.

| Fichier de `route/` | Rôle |
|---|---|
| `Zones.pm` | **plan du décor, à modifier pour déplacer ou ajouter des choses** : longueur, arrivée, tunnel, passages, villes, ponts, portiques, arches |
| `prolonger.pl` | garde les 11 premiers km de l'axe, génère la suite (règles de `tools/trace.pl`) |
| `formes.pl` | écrit les formes neuves (P3D) et les matériaux lumineux ; couleurs et éclats en tête |
| `construire.sh` (v27) | écrit aussi `jour.txt` : les réglages de l'étape nuit avec leurs valeurs d'origine ; `tout.sh` en tire `../archive/donnees/IOM_SNAEFELL_JOUR.PLM` (option `nuit` du mod) |
| `Terre.pm` | v24 : sol de terre le long de l'autoroute (profil accotement / fossé / champs / talus, rampes des ponts, vallées de `Zones.pm`) ; réglages en tête |
| `terre.pl` | v24 : remplace le relief du jeu par ce sol dans la grille du décor : ce qui est posé « au sol » (`--sol`, `--jusquau-sol`, villes) suit les champs |
| `formes.pl` (v25) | campagne : hameaux, fermes, éoliennes (`@HAMEAUX`, `$FERMES`, `@EOLIENNES` de `Zones.pm`), haies bocagères faites en géométrie (une copie de `HEDGE_02` pèse environ 1 500 sommets : 2 000 haies auraient ajouté plus de 100 Mo) ; v26 : routes secondaires, ligne haute tension, station-service, chantier, château, lac (matériau RIVER_SLOW du jeu), bosquets, clôture, panneaux de sortie et à messages variables, parcelles labourées et roche sur les pentes. Tranchées : `@TRANCHEES` de `Zones.pm`, lues par `Terre.pm` |
| `construire.sh`, `placer.pl`, `vehicules.pl` | copies de celles d'`autoroute`, étendues à 20 tronçons |
| `trace.txt` | axe de la dernière construction |

La DLL déduit la fin du trafic de la longueur de `axe.bin` (138 m avant le bout, comme `$FIN` de `Zones.pm`).

Jusqu'à la v17, `../archive/donnees/axe.bin` et `../archive/fichiers/WIN32/` venaient du mod
`autoroute` (`construire.sh`, puis `trafic/axe.bin`). Un nouvel axe demande de recopier les
deux ensemble : les noms des acteurs `Trafic_*` des PLM dépendent de l'axe.

Après la copie, `trafic_plus.pl` réécrit dans `../archive/fichiers/WIN32/` les deux PLM
(boîtes de collision, projecteurs et lumières arrière des véhicules), les verres des feux
arrière (`AUTOROUTE_R_*.P3D`) et leur matériau (`AUTOROUTE_FEU_RGE.PMA`), à partir des fichiers
d'`autoroute`, jamais modifiés. Depuis la racine de tt3-decomp :

```
perl -Itools ../ghostrider-tt3mods/sources/trafic_plus.pl out/mods/autoroute/WIN32 \
    ../ghostrider-tt3mods/archive/fichiers/WIN32 /tmp/trafic_plus
```

Les décalages (cm, repère du véhicule) sont dans les noms (`_C<avant>_<haut>`, `_P…`, `_Q…`) :
`trafic.dll` les lit, il n'y a rien d'autre à synchroniser.

Jusqu'à la v16, `trafic_plus.pl` appelait `feux_texture.pl` : feux arrière dessinés sur la carrosserie rendus
brillants (masque tiré des triangles de l'arrière des modèles, dans l'espace UV, et de la
couleur rouge), nouveaux matériaux et textures listés dans le `.PACLOG` du circuit. Variable
`FEUX_APERCU=1` : image de contrôle du masque, sans rien écrire dans l'archive.

`trafic_plus.pl` appelle enfin `bretelle.pl` : départ sur l'aire de repos, sol de l'aire et du
biseau, glissière gauche ouverte (collision et modèle du tronçon 5), positions de départ déplacées,
ligne de départ et tracé de course recalés, marquage de la bretelle (copies déformées de
`FREEROAMING_LINE` fusionnées dans `AUTOROUTE_T05.P3D`), lampadaires de la voie d'accélération reculés,
jointure entre les tabliers, glissières (modèle et collision), balise, panneaux et lampadaires de la
bretelle ; matériaux nouveaux ajoutés au `.PACLOG`.

`trafic/src/lib.rs` reprend `../../autoroute/trafic/src/lib.rs`. Les différences :
- point d'entrée `ttml_demarrer` au lieu d'un proxy `dinput8.dll` ;
- événement `image` du modloader au lieu d'un point d'arrêt dans `GameStateManager::Update` ;
  comme `autoroute`, durée mesurée par `QueryPerformanceCounter` et travail limité à 60 Hz
  (l'événement arrive à chaque `Update`, plusieurs fois par image, et sa durée fait rouler le
  trafic environ 2,3 fois trop vite) ;
- axe lu dans `donnees/axe.bin` au lieu d'être intégré à la DLL ;
- vitesses, état de départ et touche du trafic lus dans les options (touche lue par la DLL,
  sans la partie Lua en jeu du modloader) ;
- journal du modloader au lieu de `ttmods_trafic.log` ;
- diagnostics des matrices retirés ;
- v14 : même placement qu'`autoroute` (vu fluide en jeu) : `SetPos` en coordonnées absolues,
  `SetRotDeg`, puis matrice monde du noeud écrite par `GraphNode::ForceWorldMatrix` (matrice locale
  de l'acteur, parent supposé sans transformation) ; boîtes de collision replacées sur la même
  matrice. Abandonnés : `GraphNodeChunkPool::Update` et la correction du décalage d'origine
  (v4 à v13, trafic peu fiable), `Actor::SetStaticProperty` (v6 à v13). Ancienne version :
  `trafic/lib.rs.avant_methode_autoroute`.
- v15 : volumes de visibilité (sphère et boîte monde des `BoundedVolume` du véhicule et de ses
  descendants, dans leur `VolumePool`) déplacés avec la matrice ; matrices monde des descendants
  écrites aussi. Lignes « diag » dans le journal à 5 images de la course. Version v14 : `trafic/lib.rs.v14`.
- v16 : v15 vue en jeu, trafic immobile. Retour à la méthode d'avant la v14 (`trafic/lib.rs.avant_methode_autoroute` :
  `SetPos` dans le repère du parent, moins le décalage de l'origine, puis `GraphNodeChunkPool::Update`), plus le
  déplacement des volumes de visibilité de la v15. Version v15 : `trafic/lib.rs.v15`.
- v17 : option `densite` (0 à 200 %, tirage stable par véhicule, véhicules écartés 5 km sous la route).
  `densite.pl`, lancé depuis tt3-decomp après `trafic_plus.pl`, double le parc dans les deux PLM (copies `Trafic_C` / `Trafic_D`). `feux_texture.pl` n'est
  plus appelé par `trafic_plus.pl` (copies `GHR05A` / `GHRTRK1A` : voitures vertes en jeu) ; le PACLOG du circuit est
  copié depuis autoroute avant `bretelle.pl`.
