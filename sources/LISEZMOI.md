# Sources du mod GhostRider

Ce qui sert à fabriquer `../archive/` sans en faire partie.

| Commande | Produit |
|---|---|
| `bash trafic/construire.sh` | `../archive/natif/trafic.dll` (Rust, `rustup target add x86_64-pc-windows-msvc`, pas de compilateur C) |
| `perl images.pl` | `../archive/icone.png`, `../archive/banniere.png` |

`../archive/donnees/axe.bin` et `../archive/fichiers/WIN32/` viennent du mod
`autoroute` (`construire.sh`, puis `trafic/axe.bin`). Un nouvel axe demande de recopier les
deux ensemble : les noms des acteurs `Trafic_*` des PLM dépendent de l'axe.

`trafic/src/lib.rs` reprend `../../autoroute/trafic/src/lib.rs`. Les différences :
- point d'entrée `ttml_demarrer` au lieu d'un proxy `dinput8.dll` ;
- événement `image` du modloader au lieu d'un point d'arrêt dans `GameStateManager::Update`
  (plus de limitation à 60 Hz : l'événement arrive une fois par image) ;
- axe lu dans `donnees/axe.bin` au lieu d'être intégré à la DLL ;
- vitesses et état de départ lus dans les options ;
- journal du modloader au lieu de `ttmods_trafic.log` ;
- diagnostics des matrices retirés.
