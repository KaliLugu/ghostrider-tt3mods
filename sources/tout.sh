#!/usr/bin/env bash
# Reconstruit tout GhostRider (v18 et suivantes) : route prolongée et décor, trafic, départ, densité, axe
# et DLL du trafic. Depuis n'importe où : bash sources/tout.sh
# Demande tt3-decomp à côté de ce dépôt (fichiers du jeu dans out/, mod autoroute déjà construit, jamais modifié).
# Puis, depuis la racine du dépôt : perl sources/zipper.pl archive ghostrider-<version>.zip
set -euo pipefail
G=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd); cd "$G/../tt3-decomp"
W="$G/archive/fichiers/WIN32"; B=$(mktemp -d); trap 'rm -rf "$B"' EXIT
bash "$G/sources/route/construire.sh" "$B/route" > "$B/route.log" 2>&1 || { tail -20 "$B/route.log"; exit 1; }
grep -E '^(prolong|formes|ville|trafic|lumieres|sol|murs|terre|campagne|haies|lac|routes|chateau|ligne|chantier|panneaux|bosquets|cloture|jour)' "$B/route.log"
cp -r "$B/route/WIN32/GRAPH" "$W/"
perl -Itools "$G/sources/trafic_plus.pl" "$B/route/WIN32" "$W" "$B/trafic" > "$B/trafic.log" 2>&1 || { tail -20 "$B/trafic.log"; exit 1; }
grep '^course' "$B/trafic.log"
perl "$G/sources/densite.pl" "$W/LEVELS/IOM_SNAEFELL" | tail -1
# v27 : option nuit = false : meme PLM principal avec les reglages d'heure du jeu (route/jour.txt), pose par setup.lua
perl tools/plm.pl set "$W/LEVELS/IOM_SNAEFELL/IOM_SNAEFELL.PLM" "$G/archive/donnees/IOM_SNAEFELL_JOUR.PLM" "@$B/route/jour.txt" | tail -1
perl -e 'my @r; while (<>) { next if /^#/; my @v = split; push @r, pack("f<6", @v[1..6]) } print pack("V", scalar @r), @r' "$B/route/trace.txt" > "$G/archive/donnees/axe.bin"
cp "$B/route/trace.txt" "$G/sources/route/trace.txt"
bash "$G/sources/trafic/construire.sh" 2>&1 | tail -1
