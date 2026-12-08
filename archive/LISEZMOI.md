# Mod « GhostRider »

Une autoroute **2 × 3 voies en viaduc** de 12 km, de nuit, au-dessus du sud de l'île, sur la
course **Clypse – section 1** : 368 lampadaires, glissières et terre-plein en béton, trafic
dans les deux sens, phare sur les GSX-R. Livrée noire : mod `black_gsxr`, requis.

Mod de référence du **format 2** ([docs/format-mod.md](../../../../docs/format-mod.md),
[docs/modloader.md](../../../../docs/modloader.md)) : ce dossier est exactement le contenu de
l'archive `ghostrider-1.zip`.

## Contenu

```
ghostrider/
├── mod.toml               manifeste : options, [jeu], [dll]
├── LISEZMOI.md
├── icone.png              256 × 256
├── banniere.png           1280 × 320
├── setup.lua              installer : phare ; demarrer : touche du trafic
├── lua/ppf.lua            ajout d'un acteur enfant dans un prefab .PPF
├── donnees/
│   ├── phare.xml          acteur « Phare » ({uid}, {intensite}, {portee} remplacés)
│   └── axe.bin            axe de l'autoroute, lu par trafic.dll
├── fichiers/WIN32/
│   ├── LEVELS/IOM_SNAEFELL/…/*.PLM (2)       nuit, tracé, décor et véhicules placés
│   ├── PACLOG/LEVELS/IOM_SNAEFELL/…/*.PACLOG  ressources ajoutées
│   └── GRAPH/…                                viaduc, lampadaires, véhicules (P3D, PSI, PMA, PTX)
└── natif/trafic.dll       fait rouler les véhicules (ABI ttml)
```

## Ce que montre chaque partie

| Partie | Usage du format |
|---|---|
| `fichiers/` | décor et circuit : fichiers propres au mod, remplacés en entier |
| `installer` + `lua/` + `donnees/phare.xml` | les `.PPF` des GSX-R ne sont pas remplacés : `ttm.fichiers.modifier` y insère l'acteur « Phare ». Un autre mod peut modifier les mêmes fichiers. Avec les valeurs par défaut, le résultat est identique, à l'octet près, aux `.PPF` du mod `autoroute` |
| `[options]` | phare (oui/non, intensité, portée), vitesse de chaque voie, trafic au départ, touche |
| `natif/trafic.dll` | ABI `ttml` : événement `image`, options lues par `api->option`, axe lu dans `donnees/`, fonctions `basculer` et `actif` exposées à Lua |
| `demarrer` | la touche `touche_trafic` (F7) appelle `ttm.natif["trafic"].basculer()` |
| `[jeu] builds` | la DLL lit la table des acteurs à une adresse fixe : seul ce build de `TT3.exe` est accepté |
| `[dll] modifiees = []` | aucun octet d'un module existant n'est modifié : la DLL ne fait qu'appeler des fonctions exportées du jeu |
| `dependances`, `incompatibles` | `black_gsxr` va avec le phare ; `autoroute` et `ligne_droite` posent les mêmes fichiers |

Pas de `fichiers/RACINE/` ni de `ttm.reglages` : le mod n'a rien à poser à côté de `TT3.exe`
et ne touche pas aux réglages du moteur.

## Y accéder

Lancer **Clypse – section 1**, seul (contre-la-montre), n'importe quelle condition (toutes
réglées en nuit). Départ sur une ligne droite de 2,6 km, face à l'est. **F7** arrête ou
relance le trafic.

## État

- Autoroute, lumières, phare, course jusqu'à l'arrivée : **testés en jeu** (mod `autoroute`).
- Trafic : **jamais vu en jeu**. Cette DLL est le portage sur l'ABI `ttml` de celle
  d'`autoroute`, elle-même pas encore confirmée. Dans le journal du modloader, attendu :
  « trafic: pret ; points de l'axe = … », puis « acteurs du trafic trouves = 222 ».
- `setup.lua` n'a été exécuté par aucun hôte : l'insertion du phare a été vérifiée par un
  script équivalent, pas en Lua.

Sources de la DLL et des images : `../sources/`.
