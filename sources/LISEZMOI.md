# Sources du mod GhostRider

Ce qui sert à fabriquer `../archive/` sans en faire partie.

| Commande | Produit |
|---|---|
| `bash trafic/construire.sh` | `../archive/natif/trafic.dll` (Rust, `rustup target add x86_64-pc-windows-msvc`, pas de compilateur C) |
| `perl images.pl` | `../archive/icone.png`, `../archive/banniere.png` |
| `perl sources/zipper.pl archive ghostrider-<version>.zip` (depuis la racine du dépôt) | archive importable dans le modloader |

`../archive/donnees/axe.bin` et `../archive/fichiers/WIN32/` viennent du mod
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

`trafic_plus.pl` appelle `feux_texture.pl` : feux arrière dessinés sur la carrosserie rendus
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
