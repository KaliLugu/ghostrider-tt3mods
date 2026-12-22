#!/usr/bin/env bash
# Version GhostRider de autoroute/construire.sh : axe prolonge a 18,9 km (prolonger.pl, 11 premiers km
# identiques), 20 troncons, decor de formes.pl (tunnel, villes, ponts, arches...), plan dans Zones.pm.
# Ecrit dans un dossier de travail a donner en argument ; le mod autoroute n'est jamais modifie.
#   bash ../ghostrider-tt3mods/sources/route/construire.sh DOSSIER   (depuis la racine de tt3-decomp)
# Texte d'origine : reconstruit le mod "autoroute" (version 22e) : autoroute de nuit a 6 voies, avec virages,
# montees et descentes, sur la course Clypse section 1. Ne depend plus du mod ligne_droite
# (sa logique est generalisee dans placer.pl), seulement de ses fichiers de base.
# A lancer depuis la racine du depot : bash out/mods/autoroute/construire.sh [GRAINE]
#
#   1. axe : tools/trace.pl (regles ICTAAL / RAA, voir GEOMETRIE.md), garde au-dessus du relief ;
#   2. 13 troncons de 945 m : bitume + lignes plies le long de l'axe, lampadaires poses
#      (tools/p3dcourbe.pl), reunis en un modele par troncon (tools/p3dmerge.pl) ;
#   3. placer.pl : trace de course, depart, arrivee, sol (boites de collision ajoutees),
#      bandes de bitume, lumieres des lampadaires ;
#   4. nuit, liste de ressources, phare des GSX-R.
# Historique (versions 1 a 11, piste droite) : LISEZMOI.md.
set -euo pipefail
M=${1:?usage: construire.sh DOSSIER}; mkdir -p "$M"
R=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); export PERL5LIB="$R"
L=WIN32/LEVELS/IOM_SNAEFELL
T=$L/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PLM
P=$L/IOM_SNAEFELL.PLM
PL=WIN32/PACLOG/Levels/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PACLOG
PK=TT3/WIN32/PKG/CHUNK_0
G=WIN32/GRAPH
NT=$(perl -MZones -e 'print $Zones::NT')                                      # troncons de bitume (objets porteurs : 10 marquages + 3 vehicules)
base() { if [ -f "out/mods/plm_norespawn/$1" ]; then echo "out/mods/plm_norespawn/$1"; else echo "out/$1"; fi; }

# --- sources du jeu (extraites dans out/ si absentes)
need() {  # chemin-sous-out PKG
    [ -f "out/$1" ] || perl tools/pkgextract.pl "$PK/$2" out "$(perl -e '(my $p = shift) =~ tr{/}{\\}; print "^", quotemeta($p), "\$"' "$1")" >/dev/null
    [ -f "out/$1" ] || { echo "introuvable : $1" >&2; exit 1; }
}
for f in ROADS/MESH/TARMAC_LARGE_04.P3D ROADS/TARMAC_LARGE/TARMAC_LARGE_01_A.PSI \
         ROADS/LINES/MESH/FREEROAMING_LINE.P3D ROADS/LINES/FREEROAMING_LINE.PSI ROADS/LINES/PMA/FREEROAMING_LINE.PMA \
         ROADS/LINES/MESH/FREEROAMING_DOTTED_LINE.P3D ROADS/LINES/FREEROAMING_DOTTED_LINE.PSI ROADS/LINES/PMA/FREEROAMING_DOTTED_LINE.PMA \
         TRACKS/COMMON/PROPS/MESH/LIGHTPOLE07C.P3D TRACKS/COMMON/PROPS/LIGHTPOLE07C.PSI TRACKS/COMMON/PROPS/PMA/LIGHTPOLE07A.PMA TRACKS/COMMON/PROPS/PMA/LIGHTPOLEGLASS07A.PMA \
         TRACKS/COMMON/PROPS/MESH/GUARDRAIL02A.P3D TRACKS/COMMON/PROPS/GUARDRAIL02A.PSI TRACKS/COMMON/PROPS/PMA/GUARDRAIL02A.PMA \
         TRACKS/COMMON/PROPS/MESH/NEWJERSEY03A.P3D TRACKS/COMMON/PROPS/NEWJERSEY03A.PSI TRACKS/COMMON/PROPS/PMA/NEWJERSEY03A.PMA \
         TRACKS/COMMON/PROPS/MESH/CONCRETESMALLWALL02A.P3D TRACKS/COMMON/PROPS/CONCRETESMALLWALL02A.PSI TRACKS/COMMON/PROPS/PMA/CONCRETEWALL01A.PMA \
         TRACKS/COMMON/PROPS/MESH/CONCRETEWALLPILLAR01A.P3D TRACKS/COMMON/PROPS/PMA/TRAFFICLIGHT01A.PMA; do
    need "$G/$f" CHUNK_0_PART0001.PKG; done
need "$T" CHUNK_0_PART0000.PKG; need "$P" CHUNK_0_PART0000.PKG
[ -f out/terrain_ile.obj ] || { echo "relief absent : perl tools/p3d2obj.pl --terrain out/WIN32/GRAPH/PROPS/TERRAIN/MESH out/terrain_ile.obj" >&2; exit 1; }

rm -rf "$M/WIN32" "$M/COMMON"; mkdir -p "$M/$L/TRACK_CLYPSE_1" "$M/$G/ROADS/MESH" "$M/$G/ROADS/TARMAC_LARGE"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# --- 1. axe
perl "$R/prolonger.pl" out/mods/autoroute/trace.txt "$M/trace.txt" out/terrain_ile.obj "$(perl -MZones -e 'print int($Zones::LONG) + 1')"   # v15 : reste au-dessus du terrain du jeu

# --- 1b. v22 : vehicules du trafic (modele du jeu + feux, avant vers -y), places par placer.pl ; v22e : materiaux
# lumineux (phares, feux arriere, verre des lampadaires : TMP/LP_LAMP.PSI, utilise par les troncons)
for t in LIGHT_D LIGHT_M; do need "$G/TRACKS/COMMON/PROPS/TEXTURES/$t.PTX" CHUNK_0_PART0001.PKG; done
for v in CAR05A CAR06A CAR07A CAR08A TRUCK01A; do need "$G/TRACKS/COMMON/PROPS/MESH/$v.P3D" CHUNK_0_PART0001.PKG; need "$G/TRACKS/COMMON/PROPS/$v.PSI" CHUNK_0_PART0001.PKG; done
perl "$R/vehicules.pl" "$TMP" "$M/$G" "$TMP/vehicules.txt" | grep "^vehicule"

# --- 2. troncons. Bitume : dalle du jeu 165 x 4 (990 x 23,7 m), a plat, texture sans ses bords
# (--marge 0.2 : bords transparents, voir LISEZMOI), etiree a 945 x 30 m par le pliage ; dessus a
# 0,037 dans la dalle, abaisse d'autant : dessus du bitume = dessus du sol. Lignes 1 cm au-dessus.
# v16 : profil en travers d'une 2 x 3 voies (distances a l'axe) : terre-plein en beton (0), ligne
# continue (1,25), tirets (4,75 ; 8,25), ligne de bord (11,75), glissiere (14,0), lampadaire (14,5),
# rive en beton du tablier (14,9) ; sous la route, deux colonnes de pile (+-7,5) tous les 60 m.
# v17 : marquage britannique (Traffic Signs Manual, chapitre 5) : traits entre voies de 2 m tous
# les 9 m, 150 mm (diagramme 1005.1) ; lignes de bord continues de 200 mm (1012). Plots lumineux
# tous les 18 m : rouges au bord gauche, ambre cote terre-plein, blancs entre les voies (petit bloc
# dont tous les points de texture visent la couleur voulue dans un materiau emissif). Panneaux de
# l'ile (virages, vent lateral, direction, aire de repos, bornes du TT) sur la rive gauche.
perl tools/p3drepeat.pl "out/$G/ROADS/MESH/TARMAC_LARGE_04.P3D" "$TMP/bitume.p3d" --rows 165 --cols 4 --sans-lod --plat --marge 0.2 >/dev/null
SEG=$(perl -MZones -e 'print $Zones::SEG')
PR=out/$G/TRACKS/COMMON/PROPS
SG=out/$G/PROPS/SIGNS
perl tools/p3dscatter.pl "out/$G/ROADS/LINES/MESH/FREEROAMING_LINE.P3D" "$TMP/bords.p3d" --x -11.75,-1.25,1.25,11.75 --long $(perl -e "print $SEG - 33") --pas 32.99 --etire 5 --echelle 0.73,1 >/dev/null   # 146 -> 200 mm
perl tools/p3dscatter.pl "out/$G/ROADS/LINES/MESH/FREEROAMING_DOTTED_LINE.P3D" "$TMP/tirets.p3d" --x -8.25,-4.75,4.75,8.25 --long "$SEG" --pas 9 --echelle 1,2.081 >/dev/null     # tiret 4,16 -> 2 m, 150 mm
perl tools/p3dscatter.pl "$PR/MESH/GUARDRAIL02A.P3D" "$TMP/railg.p3d" --x -14 --long $(perl -e "print $SEG - 12.4") --pas 12.4 --etire 5 --lod 1 >/dev/null              # glissiere : element de 2,48 m etire a 12,4 m
perl tools/p3dscatter.pl "$PR/MESH/GUARDRAIL02A.P3D" "$TMP/raild.p3d" --x 14 --long $(perl -e "print $SEG - 12.4") --pas 12.4 --etire 5 --lod 1 --demi-tour >/dev/null # cote droit : copies retournees (y de -12,4 a 0)
perl tools/p3dscatter.pl "$PR/MESH/NEWJERSEY03A.P3D" "$TMP/tpc.p3d" --x 0 --long $(perl -e "print $SEG - 6.68") --pas 6.678 --etire 2 --lod 1 >/dev/null                 # separateur de 3,34 m etire a 6,7 m
perl tools/p3dscatter.pl "$PR/MESH/CONCRETESMALLWALL02A.P3D" "$TMP/rive.p3d" --x -14.9,14.9 --long $(perl -e "print $SEG - 8.56") --pas 8.556 --etire 6 >/dev/null      # muret de 1,43 m etire a 8,6 m
# panneaux : [abscisse, modele, PSI], sur la rive gauche (sens de la course) ; 250 m avant chaque virage
# (debut de la clothoide), direction et vent lateral apres le depart, aire de repos, une borne par mile.
perl - "$M/trace.txt" > "$TMP/panneaux.txt" <<'PERL'
use Zones; my ($tr) = @ARGV; open(my $t, '<', $tr) or die; my (@el, $prev);
while (<$t>) { last unless /^#/; if (/^#\s+(\d+) m\s+(clothoide|arc|droite)\s+(\d+) m\s*(.*)$/) { push @el, [$1, $2, $4] } }
my @p; my $d = 'SIGNS/TRAFFIC/MESH'; my $snap = sub { my $s = shift; my $q = int(($s - 30) / 60 + 0.5) * 60 + 30; $q };   # entre deux lampadaires
for my $i (1 .. $#el) { next unless $el[$i][1] eq 'arc' && $el[$i - 1][1] eq 'clothoide'; my $g = $el[$i][2] =~ /gauche/ ? 'BENDLEFT' : 'BENDRIGHT';
    push @p, [$snap->($el[$i - 1][0] - 250), "$d/$g.P3D", "SIGNS/TRAFFIC/WARNING/$g.PSI"] }
push @p, [$snap->(2350), "$d/CASTLETOWNDOUGLASPEELA1.P3D", 'SIGNS/TRAFFIC/DIRECTION/CASTLETOWNDOUGLASPEELA1.PSI'],
         [$snap->(2700), "$d/SIDEWINDS.P3D", 'SIGNS/TRAFFIC/WARNING/SIDEWINDS.PSI'],
         [$snap->(6200), "$d/LAYBY1MILE.P3D", 'SIGNS/TRAFFIC/INFORMATION/LAYBY1MILE.PSI'];
for my $k (1 .. 6) { my $s = 1913 + 1609.344 * $k; last if $s > 12200; push @p, [$snap->($s) + 20, 'SIGNS/MILESTONES_PANELS/MESH/MS01.P3D', sprintf('SIGNS/MILESTONES_PANELS/MS%02d.PSI', $k)] }
my %vu; for my $q (@p) { $q->[0] += 60 while $vu{ $q->[0] }; $vu{ $q->[0] } = 1 }     # deux panneaux au meme endroit : le second 60 m plus loin
print map { "$_->[0] $_->[1] $_->[2]\n" } grep { !Zones::rive_prise($_->[0] - 1, $_->[0] + 1) && $_->[0] < $Zones::FIN } sort { $a->[0] <=> $b->[0] } @p;
PERL
while read -r s m p; do need "$G/PROPS/$m" CHUNK_0_PART0001.PKG; need "$G/PROPS/$p" CHUNK_0_PART0001.PKG; done < "$TMP/panneaux.txt"
echo "panneaux : $(wc -l < "$TMP/panneaux.txt")"
# v19 : decor exterieur. Une ligne par objet : "s0|mode|source|materiau|options de p3dcourbe" (mode poser
# ou souple ; source sous out/WIN32/GRAPH, ou fichier deja construit ; materiau : PSI ou DATA:/....PMA).
# L'objet va dans le troncon qui contient s0. Grille du relief pour poser au sol (tools/relief.pl).
GR=$TMP/relief.txt
perl tools/relief.pl out/terrain_ile.obj "$GR" --pas 25 --zone "$(perl -e 'my ($a,$b,$c,$d)=(9e9,-9e9,9e9,-9e9); open(my $t,"<",shift); while(<$t>){ next if /^#/; my @v=split; $a=$v[1] if $v[1]<$a; $b=$v[1] if $v[1]>$b; $c=$v[2] if $v[2]<$c; $d=$v[2] if $v[2]>$d } printf "%d,%d,%d,%d",$a-900,$b+900,$c-900,$d+900' "$M/trace.txt")" >/dev/null
# v24 : sol de terre le long de l'autoroute (Terre.pm) : la grille du decor le suit ; formes.pl garde le relief du jeu
cp "$GR" "$TMP/relief_jeu.txt"; perl "$R/terre.pl" "$M/trace.txt" "$TMP/relief_jeu.txt" "$GR"
# aire d'autoroute, a gauche, sur la droite de s = 3 462 a 4 342 : plate-forme au niveau de la route
# (dalle 59 x 8 = 354 x 45,6 m, de 15,2 a 60,8 m de l'axe), rive, piles, batiments, lampadaires, buissons
perl tools/p3drepeat.pl "out/$G/ROADS/MESH/TARMAC_LARGE_04.P3D" "$TMP/aire0.p3d" --rows 59 --cols 8 --sans-lod --plat --marge 0.2 >/dev/null
perl tools/p3dscatter.pl "$TMP/aire0.p3d" "$TMP/aire1.p3d" --x -38 --long 0 --pas 1 >/dev/null
perl tools/p3dscatter.pl "$PR/MESH/CONCRETESMALLWALL02A.P3D" "$TMP/aire2.p3d" --x -61 --long 340 --pas 8.556 --etire 6 >/dev/null
# v20 : bretelles en biseau de 200 m avant et apres l'aire (le tablier s'elargit puis se resserre),
# ligne de bord de la bretelle et de l'aire ; plus de murets en travers aux deux bouts.
perl tools/p3drepeat.pl "out/$G/ROADS/MESH/TARMAC_LARGE_04.P3D" "$TMP/bis0.p3d" --rows 34 --cols 8 --sans-lod --plat --marge 0.2 >/dev/null
perl tools/p3dscatter.pl "$TMP/bis0.p3d" "$TMP/bis1.p3d" --x -38 --long 0 --pas 1 >/dev/null
perl tools/p3dscatter.pl "$PR/MESH/CONCRETESMALLWALL02A.P3D" "$TMP/bis2.p3d" --x -61 --long 192 --pas 8.556 --etire 6 >/dev/null
perl tools/p3dscatter.pl "out/$G/ROADS/LINES/MESH/FREEROAMING_LINE.P3D" "$TMP/bis3.p3d" --x -59.5 --long 170 --pas 32.99 --etire 5 --echelle 0.73,1 >/dev/null
perl tools/p3dscatter.pl "out/$G/ROADS/LINES/MESH/FREEROAMING_LINE.P3D" "$TMP/aire3.p3d" --x -59.5 --long 320 --pas 32.99 --etire 5 --echelle 0.73,1 >/dev/null
B=TRACKS/COMMON/BUILDINGS; W=TRACKS/COMMON/PROPS/MESH/CONCRETESMALLWALL02A.P3D; WP=$PR/CONCRETESMALLWALL02A.PSI
perl - "$G" > "$TMP/decor.txt" <<'PERL'
use Zones; my ($G) = @ARGV; my $W = 'TRACKS/COMMON/PROPS/MESH/CONCRETESMALLWALL02A.P3D'; my $WP = "out/$G/TRACKS/COMMON/PROPS/CONCRETESMALLWALL02A.PSI";
my $B = 'TRACKS/COMMON/BUILDINGS'; my $L = 'TRACKS/COMMON/PROPS/MESH/LIGHTPOLE07C.P3D'; my $LP = "out/$G/TRACKS/COMMON/PROPS/LIGHTPOLE07C.PSI";
sub l { print join('|', @_), "\n" } sub ls { my ($a, $b, $p) = @_; my @s; for (my $s = $a; $s <= $b + 1e-6; $s += $p) { push @s, sprintf '%.1f', $s } join ',', @s }
# aire
l(3820, 'souple', 'TMP:aire1.p3d', "out/$G/ROADS/TARMAC_LARGE/TARMAC_LARGE_01_A.PSI", '--s0 3820 --z -0.037');
l(3820, 'souple', 'TMP:aire2.p3d', $WP, '--s0 3820 --z -0.70');
my $LN = "out/$G/ROADS/LINES/FREEROAMING_LINE.PSI"; my $TP = "out/$G/ROADS/TARMAC_LARGE/TARMAC_LARGE_01_A.PSI";
l(3820, 'souple', 'TMP:aire3.p3d', $LN, '--s0 3820 --z -0.033');
for my $b ([3620, '3620,3820'], [4174, '4374,4174']) { my ($s0, $bi) = @$b; my $o = "--s0 $s0 --biseau $bi --ancre -15.2";
    l($s0, 'souple', 'TMP:bis1.p3d', $TP, "$o --z -0.037"); l($s0, 'souple', 'TMP:bis2.p3d', $WP, "$o --z -0.70"); l($s0, 'souple', 'TMP:bis3.p3d', $LN, "$o --z -0.033") }
l(3700, 'poser', $W, $WP, '--s 3700,3760 --lat -28 --echelle-objet 5,1.5,14 --z -1.15 --jusquau-sol GR');
l(4234, 'poser', $W, $WP, '--s 4234,4294 --lat -28 --echelle-objet 5,1.5,14 --z -1.15 --jusquau-sol GR');
l(3850, 'poser', $W, $WP, '--s ' . ls(3850, 4150, 60) . ' --lat -28,-50 --echelle-objet 5,1.5,14 --z -1.15 --jusquau-sol GR');
l(3900, 'poser', "$B/MESH/GASSTATION01A.P3D", "out/$G/$B/GASSTATION01A.PSI", '--s 3900 --lat -45');
l(3955, 'poser', "$B/MESH/GASSTATION02A.P3D", "out/$G/$B/GASSTATION02A.PSI", '--s 3955 --lat -29');
l(3990, 'poser', "$B/MESH/SHOP03A.P3D", "out/$G/$B/SHOP03A.PSI", '--s 3990 --lat -48');
l(4060, 'poser', "$B/MESH/TOILETTES01A.P3D", "out/$G/$B/TOILETTES01A.PSI", '--s 4060 --lat -50');
l(3850, 'poser', $L, $LP, '--s ' . ls(3850, 4150, 50) . ' --lat -59');
l(3830, 'poser', 'VEGETATIONS/BUSHES/EGGBUSH/MESH/EGG_BUSH.P3D', "out/$G/VEGETATIONS/BUSHES/EGGBUSH/EGG_BUSH.PSI", '--s ' . ls(3830, 4160, 11) . ' --lat -59.9');
# zone industrielle, au sol a droite (s 7 600 a 8 400), ecran anti-bruit de 3,3 m sur la rive de ce cote
l(7700, 'poser', "$B/MESH/HANGAR01A.P3D", "out/$G/$B/HANGAR01A.PSI", '--s 7700 --lat 95 --sol GR');
l(7820, 'poser', "$B/MESH/HANGAR02A.P3D", "out/$G/$B/HANGAR02A.PSI", '--s 7820 --lat 128 --rot 90 --sol GR');
l(7950, 'poser', "$B/MESH/HANGAR03A.P3D", "out/$G/$B/HANGAR03A.PSI", '--s 7950 --lat 100 --sol GR');
l(7760, 'poser', "$B/MESH/SHED03A.P3D", "out/$G/$B/SHED03A.PSI", '--s 7760 --lat 165 --sol GR');
l(8050, 'poser', 'TRACKS/COMMON/PROPS/MESH/TANK01A.P3D', "out/$G/TRACKS/COMMON/PROPS/TANK01A.PSI", '--s 8050,8150 --lat 175 --rot 90 --sol GR');
l(8250, 'poser', 'TRACKS/COMMON/PROPS/MESH/METALCONTAINER01A.P3D', "out/$G/TRACKS/COMMON/PROPS/METALCONTAINER01A.PSI", '--s 8250,8262,8274 --lat 110,114 --rot 90 --sol GR');
l(7680, 'poser', $L, $LP, '--s ' . ls(7680, 8280, 120) . ' --lat 75 --demi-tour --sol GR');
l(7620, 'poser', 'VEGETATIONS/HEDGES/MESH/HEDGE_02.P3D', "out/$G/VEGETATIONS/HEDGES/HEDGE_02.PSI", '--s ' . ls(7620, 8380, 18) . ' --lat 68 --sol GR');
l(7600, 'poser', $W, $WP, '--s ' . ls(7600, 8400, 8.5) . ' --lat 14.95 --echelle-objet 1,6,3 --z 1.33');
# ponts au-dessus : tablier de 120 x 10 x 1,2 m a 6,5 m au-dessus de la route, garde-corps, piles jusqu'au sol
for my $s (@Zones::PONTS_DECOR) { l($s, 'poser', $W, $WP, "--s $s --lat 0 --echelle-objet 186,7,1.1 --z 6.99 --sans-devers");
    l($s, 'poser', $W, $WP, sprintf('--s %.1f,%.1f --lat 0 --echelle-objet 186,0.2,1 --z 8.14', $s - 4.8, $s + 4.8));
    l($s, 'poser', $W, $WP, "--s $s --lat -45,-22,22,45 --echelle-objet 3,3,14 --z 6.5 --sans-devers --jusquau-sol GR") }
# v21 : haies sur les bords du tablier, par portions de 150 m (une sur deux de chaque cote, en quinconce),
# derriere glissieres, lampadaires et panneaux (a 15,7 m de l'axe) ; pas devant l'aire ni l'ecran anti-bruit
my $H = 'VEGETATIONS/HEDGES/MESH/HEDGE_02.P3D'; my $HP = "out/$G/VEGETATIONS/HEDGES/HEDGE_02.PSI"; my $nh = 0;
for my $c ([-15.7, 2650, 3550, 4450], [15.7, 2800, 7550, 8450]) { my ($lat, $s1, $x0, $x1) = @$c;
    for (my $a = $s1; $a + 150 < $Zones::FIN; $a += 300) { next if $a + 150 > $x0 && $a < $x1 || Zones::rive_prise($a, $a + 150);
        l($a, 'poser', $H, $HP, '--s ' . ls($a, $a + 150, 7) . " --lat $lat --echelle-objet 1,1.4,1" . ($lat > 0 ? ' --demi-tour' : '')); $nh++ } }
print STDERR "haies : $nh portions de 150 m\n";
# panneaux publicitaires sur la rive gauche, tous les ~400 m (entre deux lampadaires du troncon)
my $SEG = 12288 / 13; my $k = 0;
for (my $s = 2500; $s < $Zones::FIN - 50; $s += 400) { my $i = int($s / $SEG); my $q = $i * $SEG + 30 + 60 * int(($s - $i * $SEG) / 60); my $m = $k++ % 2; next if Zones::rive_prise($q);
    l($q, 'poser', $m ? 'TRACKS/COMMON/SPONSORS/MESH/SPONSORPANEL01A.P3D' : 'PROPS/MARKETING/PANEL/MESH/PANEL_HEAVY_BRAND_01.P3D',
      $m ? "out/$G/TRACKS/COMMON/SPONSORS/SPONSORPANEL01A.PSI" : "out/$G/PROPS/MARKETING/PANEL/PANEL_HEAVY_BRAND_01.PSI", sprintf('--s %.1f --lat -14.75 --z 1.0', $q)) }
PERL
while IFS='|' read -r s mode src mat opt; do
    case $src in TMP:*) ;; *) need "$G/$src" CHUNK_0_PART0001.PKG ;; esac
    case $mat in out/*) need "${mat#out/}" CHUNK_0_PART0001.PKG ;; esac
done < "$TMP/decor.txt"
echo "decor : $(wc -l < "$TMP/decor.txt") objets ou files d'objets"
sed -i "s|out/$G/TRACKS/COMMON/PROPS/LIGHTPOLE07C.PSI|$TMP/LP_LAMP.PSI|" "$TMP/decor.txt"   # v22e : verre des lampadaires plus lumineux
# lumieres de l'aire et de la zone industrielle, sous la tete des lampadaires (monde) : pour placer.pl
perl - "$M/trace.txt" "$GR" > "$M/lumieres_decor.txt" <<'PERL'
my ($tr, $gr) = @ARGV; my @T; open(my $t, '<', $tr) or die; while (<$t>) { next if /^#/; my @v = split; $T[$v[0]] = [@v[1 .. 6]] }
my %R; open(my $g, '<', $gr) or die; my ($C, $x0, $y0) = (split ' ', scalar <$g>)[1 .. 3]; while (<$g>) { my ($i, $j, $z) = split; $R{"$i $j"} = $z }
sub sol { my ($x, $y) = @_; my ($sw, $sz) = (0, 0); my ($ci, $cj) = (int(($x - $x0) / $C), int(($y - $y0) / $C));
    for my $di (-3 .. 3) { for my $dj (-3 .. 3) { my $z = $R{ ($ci + $di) . ' ' . ($cj + $dj) } // next; my $d = (($ci + $di + 0.5) * $C + $x0 - $x)**2 + (($cj + $dj + 0.5) * $C + $y0 - $y)**2; $sw += 1 / ($d + 1); $sz += $z / ($d + 1) } } $sz / $sw }
sub W { my ($s, $r) = @_; my $a = $T[int $s]; my $c = $a->[3] / 57.29578; ($a->[0] + $r * sin($c), $a->[1] - $r * cos($c), $a->[2] + $r * $a->[5]) }
for (my $s = 3850; $s <= 4150; $s += 50) { my @w = W($s, -55.4); printf "%.2f %.2f %.2f\n", @w[0, 1], $w[2] + 11 }        # aire : bras vers la route
for (my $s = 7680; $s <= 8280; $s += 120) { my @w = W($s, 78.6); printf "%.2f %.2f %.2f\n", @w[0, 1], sol(@w[0, 1]) + 11 }   # zone : bras vers la zone
PERL
echo "lumieres du decor : $(wc -l < "$M/lumieres_decor.txt")"
for f in MESH/RIVER.P3D RIVER_SLOW.PSI PMA/RIVER_SLOW.PMA; do need "$G/PROPS/RAILCLONES/RIVER/$f" CHUNK_0_PART0001.PKG; done   # v26 : eau du lac
perl "$R/formes.pl" "$M/trace.txt" "$GR" "$M/$G" "$TMP" "$TMP/relief_jeu.txt"; cat "$TMP/formes_lumieres.txt" >> "$M/lumieres_decor.txt"
for i in $(seq 0 $((NT - 1))); do
    N=$(printf 'AUTOROUTE_T%02d' $((i + 1))); S0=$(perl -e "print $i * $SEG"); SM=$(perl -e "print(($i + 0.5) * $SEG)")
    LS=$(perl -MZones -e "print join ',', grep { !Zones::couvert(\$_) } map { $S0 + 60 * \$_ } 0 .. 15")       # lampadaires : tous les 60 m depuis le debut du troncon
    PS=$(perl -e "print join ',', map { $S0 + 30 + 60 * \$_ } 0 .. 15")  # piles : entre deux lampadaires
    PO=$(perl -e "print join ',', map { $S0 + 9 + 18 * \$_ } 0 .. 51")   # plots : tous les 18 m
    PP=$(perl -e 'my ($f, @s) = (shift, split /,/, shift); my %h; open(my $t, "<", $f) or die; while (<$t>) { next if /^#/; my @v = split; $h{$v[0]} = $v[3] - $v[8] } print join ",", map { sprintf "%.1f", $h{int($_ + 0.5)} - 1.15 + 3 } @s' "$M/trace.txt" "$PS")   # profondeur : du dessous du tablier a 3 m sous le sol
    C="--trace $M/trace.txt --origine $SM"
    perl tools/p3dcourbe.pl souple "$TMP/bitume.p3d" "$TMP/b.p3d" $C --s0 "$S0" --echelle 1.2659,0.9548 --z -0.037 >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/bords.p3d" "$TMP/l1.p3d" $C --s0 "$S0" --z -0.033 >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/tirets.p3d" "$TMP/l2.p3d" $C --s0 "$S0" --z -0.033 >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/railg.p3d" "$TMP/rg.p3d" $C --s0 "$S0" >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/raild.p3d" "$TMP/rd.p3d" $C --s0 "$(perl -e "print $S0 + 12.4")" >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/tpc.p3d" "$TMP/tp.p3d" $C --s0 "$S0" >/dev/null
    perl tools/p3dcourbe.pl souple "$TMP/rive.p3d" "$TMP/rv.p3d" $C --s0 "$S0" --z -0.70 >/dev/null            # dessus du muret 5 cm sous la chaussee : epaisseur du tablier 1,1 m
    perl tools/p3dcourbe.pl poser "$PR/MESH/LIGHTPOLE07C.P3D" "$TMP/ln.p3d" $C --s "$LS" --lat -14.5 >/dev/null
    perl tools/p3dcourbe.pl poser "$PR/MESH/LIGHTPOLE07C.P3D" "$TMP/ls.p3d" $C --s "$LS" --lat 14.5 --demi-tour >/dev/null
    perl tools/p3dcourbe.pl poser "$PR/MESH/CONCRETESMALLWALL02A.P3D" "$TMP/pg.p3d" $C --s "$PS" --lat -7.5 --echelle-objet 5,1.5,14 --z -1.15 --profondeur "$PP" >/dev/null
    perl tools/p3dcourbe.pl poser "$PR/MESH/CONCRETESMALLWALL02A.P3D" "$TMP/pd.p3d" $C --s "$PS" --lat 7.5 --echelle-objet 5,1.5,14 --z -1.15 --profondeur "$PP" >/dev/null
    # plots : bloc de 15 x 9 cm, 6 cm de haut (dont 1,6 cm sous la chaussee)
    perl tools/p3dcourbe.pl poser "$PR/MESH/CONCRETEWALLPILLAR01A.P3D" "$TMP/pr.p3d" $C --s "$PO" --lat -11.6,11.6 --echelle-objet 0.9,0.6,0.035 --uv 0.776,0.04 >/dev/null
    perl tools/p3dcourbe.pl poser "$PR/MESH/CONCRETEWALLPILLAR01A.P3D" "$TMP/pa.p3d" $C --s "$PO" --lat -1.45,1.45 --echelle-objet 0.9,0.6,0.035 --uv 0.62,0.05 >/dev/null
    perl tools/p3dcourbe.pl poser "$PR/MESH/CONCRETEWALLPILLAR01A.P3D" "$TMP/pb.p3d" $C --s "$PO" --lat -8.25,-4.75,4.75,8.25 --echelle-objet 0.9,0.6,0.035 --uv 0.5,0.5 >/dev/null
    PAN=(); k=0
    while read -r s m p; do
        perl -e "exit !($s >= $S0 && $s < $S0 + $SEG)" || continue
        perl tools/p3dcourbe.pl poser "out/$G/PROPS/$m" "$TMP/sg$k.p3d" $C --s "$s" --lat -14.9 >/dev/null
        PAN+=("$TMP/sg$k.p3d" "out/$G/PROPS/$p"); k=$((k + 1))
    done < "$TMP/panneaux.txt"
    while IFS='|' read -r s mode src mat opt; do                       # decor exterieur (v19)
        perl -e "exit !($s >= $S0 && $s < $S0 + $SEG)" || continue
        case $src in TMP:*) src=$TMP/${src#TMP:} ;; *) src=out/$G/$src ;; esac
        perl tools/p3dcourbe.pl $mode "$src" "$TMP/dc$k.p3d" $C ${opt//GR/$GR} >/dev/null || { echo "decor en echec : $mode $src $opt" >&2; exit 1; }
        PAN+=("$TMP/dc$k.p3d" "$mat"); k=$((k + 1))
    done < "$TMP/decor.txt"
    while IFS='|' read -r t f m; do [ "$t" = "$i" ] && PAN+=("$f" "$m"); done < "$TMP/formes.txt"      # formes neuves (formes.pl)
    perl tools/p3dmerge.pl "$TMP/b.p3d" "out/$G/ROADS/TARMAC_LARGE/TARMAC_LARGE_01_A.PSI" "$M/$G/ROADS/MESH/$N.P3D" "$M/$G/ROADS/TARMAC_LARGE/$N.PSI" "DATA:/GRAPH/ROADS/MESH/$N.P3D" \
        "$TMP/l1.p3d" "out/$G/ROADS/LINES/FREEROAMING_LINE.PSI" "$TMP/l2.p3d" "out/$G/ROADS/LINES/FREEROAMING_DOTTED_LINE.PSI" \
        "$TMP/ln.p3d" "$TMP/LP_LAMP.PSI" "$TMP/ls.p3d" "$TMP/LP_LAMP.PSI" \
        "$TMP/rg.p3d" "$PR/GUARDRAIL02A.PSI" "$TMP/rd.p3d" "$PR/GUARDRAIL02A.PSI" "$TMP/tp.p3d" "$PR/NEWJERSEY03A.PSI" \
        "$TMP/rv.p3d" "$PR/CONCRETESMALLWALL02A.PSI" "$TMP/pg.p3d" "$PR/CONCRETESMALLWALL02A.PSI" "$TMP/pd.p3d" "$PR/CONCRETESMALLWALL02A.PSI" \
        "$TMP/pr.p3d" DATA:/GRAPH/TRACKS/COMMON/PROPS/PMA/TRAFFICLIGHT01A.PMA "$TMP/pa.p3d" DATA:/GRAPH/TRACKS/COMMON/PROPS/PMA/TRAFFICLIGHT01A.PMA \
        "$TMP/pb.p3d" DATA:/GRAPH/TRACKS/COMMON/PROPS/PMA/LIGHTPOLEGLASS07A.PMA "${PAN[@]}" | tail -2 | head -1
done

# --- 3. course, sol, bitume, lumieres
perl -Itools "$R/placer.pl" "$M/trace.txt" "$(base $T)" "$M/$T" "$(base $P)" "$M/$P" "$NT" "$M/lumieres_decor.txt" "$TMP/vehicules.txt"

# --- 4a. liste de ressources du circuit (fichier en vrac du jeu) : dalle de bitume et ses
# dependances (recopiees du PACLOG de la tuile X17_Y06), puis les materiaux cites par les troncons
# (lus dans leurs .PSI) et leurs textures, puis les troncons.
TILE=TT3/WIN32/PACLOG/Levels/IOM_SNAEFELL/TILE_X17/TILE_X17_Y06/IOM_SNAEFELL_TILE_X17_Y06.PACLOG
mkdir -p "$(dirname "$M/$PL")"
perl - "TT3/$PL" "$TILE" "$M/$PL" out "$NT" "$M/$G/ROADS/TARMAC_LARGE" "$PK" "$M" <<'PERL'
use strict; use warnings;
my ($src, $tile, $dst, $out, $nt, $psid, $pk, $mod) = @ARGV; local $/ = "\r\n";
open(my $a, "<:raw", $src) or die "$src: $!\n"; chomp(my @l = <$a>); close $a;
open(my $b, "<:raw", $tile) or die "$tile: $!\n"; chomp(my @t = grep { m{^DATA:/GRAPH/ROADS/(MESH/TARMAC_LARGE_04\.P3D|TARMAC_LARGE/)} } <$b>); close $b;
die "$tile: ressources du bitume introuvables\n" unless @t == 10;
die "$src: derniere ligne inattendue\n" unless $l[-1] =~ /TRACK_CLYPSE_1\.PLM$/;
my %have = map { $_ => 1 } @l; my @add = grep { !$have{$_}++ } @t;
sub slurp { my $f = shift; open(my $h, "<:raw", $f) or return ''; local $/; my $d = <$h>; $d }
my @psi = map { m{([^/]+)\.PSI$} } sort glob("$psid/AUTOROUTE_*.PSI");    # troncons (AUTOROUTE_Tnn) et vehicules (AUTOROUTE_V_*, v22)
die "$psid: troncons manquants\n" unless (grep { /^AUTOROUTE_T\d\d$/ } @psi) == $nt;
my %pma; for my $n (@psi) { $pma{$_}++ for slurp("$psid/$n.PSI") =~ m{(DATA:/[\x21-\x7e]+?\.PMA)}g }
for my $pma (sort keys %pma) { (my $f = $pma) =~ s{^DATA:/}{$out/WIN32/}; (my $fm = $pma) =~ s{^DATA:/}{$mod/WIN32/}; $f = $fm if -f $fm;   # materiaux du mod (v22e)
    (my $k = $pma) =~ s{^DATA:/}{WIN32\\}; $k =~ tr{/}{\\};
    system('perl', 'tools/pkgextract.pl', "$pk/CHUNK_0_PART0001.PKG", $out, '^' . quotemeta($k) . '$') unless -f $f;
    my $d = slurp($f) or die "$f: materiau introuvable\n";
    push @add, grep { !$have{$_}++ } ((grep { /\.PTX$/ } $d =~ m{(DATA:/[\x21-\x7e]+)}g), $pma) }
push @add, map { ("DATA:/GRAPH/ROADS/MESH/$_.P3D", "DATA:/GRAPH/ROADS/TARMAC_LARGE/$_.PSI") } @psi;
splice(@l, -1, 0, @add);
open(my $o, ">:raw", $dst) or die "$dst: $!\n"; print $o map { "$_\r\n" } @l; close $o;
printf "ecrit: %s (%d ressources ajoutees, %d materiaux)\n", $dst, scalar @add, scalar keys %pma;
PERL

# --- 4b.
# --- nuit (version 6). La course fixe une heure (COMMON/DATABASE/WEATHERCONDITIONS.LUA :
# 16:00 = matin clair... 15:45 = crepuscule pluie) et le systeme DayTime du PLM principal
# prend le jeu de reglages de cette heure : entites WT1_MRN_CLEAR... WT3_DSK_RAINY sous
# TIME/TIMES de IOM_SNAEFELL.PLM. Les fichiers WT*/WT*.PLM du meme nom, modifies en
# versions 1-2, n'ont rien change. Les 12 jeux passent en nuit ; 12, 13 (balade) et
# BIKESETUP (menu) ne changent pas. Valeurs d'essai, a ajuster.

mapfile -t NUIT < <(perl tools/plm.pl dump "$M/$P" | perl -e '
    my ($set, $kid, %c, @out);
    sub flush { return unless $set; for my $k (keys %c) { my ($name, %has) = ($c{$k}{name}, map { $_ => 1 } @{ $c{$k}{cls} });
        my $e = "#$k";
        if ($name eq "WT") { push @out, "$e:Environment Color=0.35;0.4;0.55;1" }
        elsif ($name eq "sun") { push @out, "$e:DirectionalLight.Color=0.55;0.65;1;1", "$e:DirectionalLight.Intensity=0.6", "$e:Use Temperature=0", "$e:GodRay=0",
            "$e:BackColor=0.02;0.03;0.06;0", "$e:SideColor=0.03;0.04;0.08;0"; push @out, "$e:Enable=0" if $has{LensFlareComponent} }
        elsif ($name eq "Sky") { push @out, "$e:Sky.Intensity=0.04", "$e:Zenith Color=0.004;0.008;0.025;0.42", "$e:Horizon Color=0.015;0.022;0.05;0.75";
            push @out, "$e:OpacityFactor=0" if $has{CloudShadowComponent} }
        elsif ($name eq "setting") { push @out, "$e:Irradiance Multiplier=0.3", "$e:Reflection Multiplier=0.35", "$e:SelfIllum Multiplicator=25",
            "$e:Bloom.Intensity=0.3", "$e:Dirt Intensity=0", "$e:Min Exposure=0.6", "$e:Max Exposure=0.6", "$e:Color Tint=0.35;0.42;0.6;0", "$e:Saturation=0.6" }
        elsif ($name eq "fog") { push @out, "$e:FogSettings.Color=0.02;0.025;0.045;1", "$e:Light Color=0.15;0.18;0.3;1", "$e:Particule Albedo=0.2;0.22;0.3;1", "$e:Sun Intensity Multiplier=0.1" } }
        %c = () }
    while (<STDIN>) {
        if (/^    \[#([0-9a-f]{8})\] (\S+)/) { my ($id, $nm) = ($1, $2); flush(); $set = $nm =~ /^WT[123]_(?:MRN|AFT|DSK)_[A-Z]+$/ ? $id : undef; $c{$id} = { name => "WT", cls => [] } if $set; $kid = $set; next }
        if (/^\S/ || /^  \[#/) { flush(); $set = undef; next }
        next unless $set;
        if (/^      \[#([0-9a-f]{8})\] (\S+)/) { $kid = $1; $c{$1} = { name => $2, cls => [] } }
        elsif (/<PlayAll::\w+::(\w+)>/) { push @{ $c{$kid}{cls} }, $1 } }
    flush(); print "$_\n" for @out;')
echo "nuit : ${#NUIT[@]} reglages"
[ "${#NUIT[@]}" -gt 200 ] || { echo "jeux d heure introuvables dans $P" >&2; exit 1; }
# v27 : option « nuit » du mod. jour.txt = memes reglages, valeurs d'origine (lues avant la nuit) : tout.sh en tire le PLM de jour
printf '%s\n' "${NUIT[@]}" > "$TMP/nuit.txt"
perl tools/plm.pl dump "$M/$P" | perl -e '
    my ($nf) = @ARGV; my (%blk, $id); while (<STDIN>) { if (/^\s*\[#([0-9a-f]{8})\]/) { $id = $1; next } push @{ $blk{$id} }, $_ if $id }
    open(my $n, "<", $nf) or die; my $k = 0;
    while (<$n>) { chomp; my ($e, $key) = /^#([0-9a-f]{8}):(.+?)=/ or die "reglage inattendu : $_\n"; my @l = @{ $blk{$e} || die "#$e absent du PLM\n" }; my $v;
        my ($c, $p) = $key =~ /^(\w+)\.(.+)$/ ? ($1, $2) : (undef, $key);
        if (defined $c) { my $in; for (@l) { if (/<PlayAll::\w+::(\w+)>/) { $in = $1 eq $c; next } if ($in && /^\s+\Q$p\E = (.*)$/) { $v = $1; last } } }
        unless (defined $v) { for (@l) { if (/^\s+\Q$key\E = (.*)$/) { $v = $1; last } } }
        die "#$e : $key introuvable\n" unless defined $v; print "#$e:$key=$v\n"; $k++ }
    print STDERR "jour : $k reglages d origine\n"' "$TMP/nuit.txt" > "$M/jour.txt"
perl tools/plm.pl set "$M/$P" "$M/$P.tmp" "${NUIT[@]}" | tail -1
mv -f "$M/$P.tmp" "$M/$P"

echo "route construite dans $M"
