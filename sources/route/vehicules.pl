#!/usr/bin/perl
# Modeles des vehicules du trafic (mod autoroute) : vehicule du jeu (niveau de detail principal), remis
# dans un repere commun : avant vers -y (comme les motos), sol a z = 0, centre en x = 0.
# Feux visibles dans deux modeles a part (objets distincts dans le PLM, poses au meme endroit que le
# vehicule, non teintes par la carrosserie) : AUTOROUTE_F_<TYPE> (2 phares), AUTOROUTE_R_<TYPE> (2 feux
# arriere, rouges par la teinte de l'objet). v22d : faits du verre des lampadaires (geometrie et UV
# d'origine), qui brille en jeu. En v22b-c, blocs tires d'un pilier de beton (UV ramenees sur un point
# emissif) dont les sommets ont une couleur noire (flux vcol) : rien de visible.
# Appele par construire.sh (depuis la racine du depot) :
#   perl out/mods/autoroute/vehicules.pl DOSSIER_TMP DOSSIER_MOD_GRAPH SORTIE.TXT
# Ecrit DOSSIER_MOD_GRAPH/ROADS/MESH/AUTOROUTE_{V,F,R}_<TYPE>.P3D et .../TARMAC_LARGE/AUTOROUTE_{V,F,R}_<TYPE>.PSI,
# et SORTIE.TXT : une ligne par type, "TYPE PSI_VEHICULE PSI_AVANT PSI_ARRIERE avant arriere demi_largeur z_phare poids"
# (avant / arriere : y du bout du vehicule, pour placer les vraies lumieres dans placer.pl).
use strict; use warnings;
my ($TMP, $MG, $OUT) = @ARGV; die "usage: $0 TMP MOD/WIN32/GRAPH SORTIE.TXT\n" unless $OUT;
my $G = 'out/WIN32/GRAPH'; my $PR = "$G/TRACKS/COMMON/PROPS"; my $D = 'DATA:/GRAPH/ROADS';
# type, rotation pour mettre l'avant vers -y, hauteur des phares, des feux arriere, poids dans le tirage
my @TYPES = (['CAR05A', 0, 0.68, 0.85, 3], ['CAR06A', 0, 0.85, 1.00, 2], ['CAR07A', 0, 0.80, 0.80, 1],
             ['CAR08A', 0, 0.68, 0.85, 3], ['TRUCK01A', -90, 1.10, 0.80, 2]);
# axe droit fictif : cap 90 (vers +y) a l'origine, le repere de sortie de p3dcourbe est alors celui du modele
my $T = "$TMP/axe_vehicules.txt"; open(my $t, '>', $T) or die "$T: $!\n";
printf $t "%d 0.000 %.3f 0.000 90.0000 0.00000 0.00000 0.0000000 0.00\n", $_, $_ - 30 for 0 .. 60; close $t;
sub run { system(@_) == 0 or die "echec : @_\n" }
sub poser { my ($in, $out, @o) = @_; run("perl tools/p3dcourbe.pl poser '$in' '$out' --trace '$T' --origine 30 @o >/dev/null") }
sub merge { my ($base, $psi, $name, @add) = @_;
    run("perl tools/p3dmerge.pl '$base' '$psi' '$MG/ROADS/MESH/$name.P3D' '$MG/ROADS/TARMAC_LARGE/$name.PSI' '$D/MESH/$name.P3D' " . join(' ', map { "'$_'" } @add) . ' >/dev/null') }
mkdir "$MG/ROADS"; mkdir $_ for "$MG/ROADS/MESH", "$MG/ROADS/TARMAC_LARGE";
# --- v22e : materiaux lumineux. Le verre des lampadaires (LIGHTPOLEGLASS07A.PMA) a EmissiveRangeMax1 = 0,3 :
# a peine visible de nuit (vu en jeu). Copies avec un eclat bien plus fort et des textures unies :
#   AUTOROUTE_FEU_BLC (phares, blanc), AUTOROUTE_FEU_RGE (feux arriere, rouge), AUTOROUTE_LAMPADR (lampadaires).
# Format : chaines precedees de leur longueur ; noms et chemins gardes de meme longueur que l'original.
# Carte _M unie blanche (v22f) : MasksRatios = (0, 1, 0, 0) du verre laisse penser que le masque d'eclat
# est le canal VERT (105 sur 255 dans LIGHT_M ; v22e : ff6900, a peine visible). En v22e, passer
# EmissiveRangeMax1 de 0,3 a 12 n'a rien change aux lampadaires : ce n'est pas l'intensite. Les PSI du lampadaire LIGHTPOLE07C qui citent ces materiaux sont ecrits dans
# TMP (LP_BLC.PSI, LP_RGE.PSI, LP_LAMP.PSI) : construire.sh s'en sert pour les troncons.
sub slurp { my $f = shift; open(my $h, '<:raw', $f) or die "$f: $!\n"; local $/; my $d = <$h>; $d }
sub spit { my ($f, $d) = @_; open(my $h, '>:raw', $f) or die "$f: $!\n"; print $h $d; close $h }
my $MP = "$MG/TRACKS/COMMON/PROPS"; mkdir "$MG/TRACKS"; mkdir "$MG/TRACKS/COMMON"; mkdir $MP; mkdir $_ for "$MP/PMA", "$MP/TEXTURES";
run("perl tools/ptxfill.pl '$PR/TEXTURES/LIGHT_D.PTX' '$MP/TEXTURES/$_->[0].PTX' $_->[1] >/dev/null") for ['FEUBL_D', 'ffffff'], ['FEURG_D', 'ff2814'], ['FEULP_D', 'fff0c8'];
run("perl tools/ptxfill.pl '$PR/TEXTURES/LIGHT_M.PTX' '$MP/TEXTURES/FEU00_M.PTX' ffffff >/dev/null");
my $V0 = slurp("$PR/PMA/LIGHTPOLEGLASS07A.PMA"); my $PSI0 = slurp("$PR/LIGHTPOLE07C.PSI");
for my $m (['AUTOROUTE_FEU_BLC', 'FEUBL_D', 40, 'BLC'], ['AUTOROUTE_FEU_RGE', 'FEURG_D', 40, 'RGE'], ['AUTOROUTE_LAMPADR', 'FEULP_D', 12, 'LAMP']) {
    my ($nm, $tex, $em, $tag) = @$m; my $x = $V0;
    ($x =~ s/LIGHTPOLEGLASS07A/$nm/) == 1 or die "nom du materiau introuvable\n";
    ($x =~ s{TEXTURES/LIGHT_D\.PTX}{TEXTURES/$tex.PTX}) == 1 && ($x =~ s{TEXTURES/LIGHT_M\.PTX}{TEXTURES/FEU00_M.PTX}) == 1 or die "textures introuvables\n";
    ($x =~ s/(EmissiveRangeMax1\x05\0\0\0)..../$1 . pack('f<', $em)/se) == 1 or die "EmissiveRangeMax1 introuvable\n";
    spit("$MP/PMA/$nm.PMA", $x);
    (my $p = $PSI0) =~ s{PMA/LIGHTPOLEGLASS07A\.PMA}{PMA/$nm.PMA}g or die "verre introuvable dans LIGHTPOLE07C.PSI\n";
    spit("$TMP/LP_$tag.PSI", $p) }
# v22d : verre du lampadaire LIGHTPOLE07C (2e geometrie, sans couleurs de sommets, brille en jeu), centre a
# l'origine, tourne pour faire face a -y (avant) ou +y (arriere) et reduit a 30 x 6 x 15 cm ; le mat
# (1re geometrie) est ramene en un point. Les autres niveaux de detail ne servent pas (poser : niveau 0).
run("perl tools/p3d2obj.pl '$PR/MESH/LIGHTPOLE07C.P3D' '$TMP/lp.obj' >/dev/null");
# v22g : feux arriere agrandis (48 x 20 cm au lieu de 30 x 15) pour mieux les voir de loin
for my $k ([F => -1, 0.30, 0.15], [R => 1, 0.48, 0.20]) { my ($tag, $sg, $lw, $lh) = @$k;
    open(my $f, '<', "$TMP/lp.obj") or die; my @l = <$f>; close $f; my ($g, @b) = (0);
    for (@l) { $g++ if /^o /; next unless $g == 2 && /^v (\S+) (\S+) (\S+)/; my @v = ($1, $2, $3);
        for my $i (0 .. 2) { $b[$i][0] = $v[$i] if !defined $b[$i][0] || $v[$i] < $b[$i][0]; $b[$i][1] = $v[$i] if !defined $b[$i][1] || $v[$i] > $b[$i][1] } }
    my @c = map { ($_->[0] + $_->[1]) / 2 } @b; my @d = map { $_->[1] - $_->[0] } @b;
    my ($sx, $sd, $sz) = ($lw / $d[0], 0.06 / $d[2], $lh / $d[1]);       # largeur, profondeur (ancienne hauteur), hauteur (ancienne largeur en y)
    $g = 0; for (@l) { $g++ if /^o /; next unless /^v (\S+) (\S+) (\S+)(.*)$/s; my ($x, $y, $z, $r) = ($1 - $c[0], $2 - $c[1], $3 - $c[2], $4);
        if ($g == 1) { $_ = "v 0 0 0$r"; next } next unless $g == 2;
        # rotation (pas un miroir, qui retournerait les faces) : dessous du verre (-z) vers -y (avant) :
        # (x, z, -y) ; vers +y (arriere) : (x, -z, y)
        $_ = sprintf "v %.5f %.5f %.5f%s", $x * $sx, -$sg * $z * $sd, $sg * $y * $sz, $r }
    open($f, '>', "$TMP/verre_$tag.obj") or die; print $f @l; close $f;
    run("perl tools/p3dpatch.pl '$PR/MESH/LIGHTPOLE07C.P3D' '$TMP/verre_$tag.p3d' --obj '$TMP/verre_$tag.obj' >/dev/null") }
open(my $o, '>', $OUT) or die "$OUT: $!\n";
for my $ty (@TYPES) {
    my ($n, $rot, $zf, $zr, $w) = @$ty; my $v = "$TMP/v_$n.p3d";
    poser("$PR/MESH/$n.P3D", $v, "--s 30 --lat 0 --rot $rot --z 0");
    run("perl tools/p3d2obj.pl '$v' '$TMP/v_$n.obj' >/dev/null");
    my @p; open(my $f, '<', "$TMP/v_$n.obj") or die; while (<$f>) { push @p, [$1, $2, $3] if /^v (\S+) (\S+) (\S+)/ } close $f;
    my ($x0, $x1, $y0, $y1, $z0) = (9e9, -9e9, 9e9, -9e9, 9e9);
    for (@p) { $x0 = $_->[0] if $_->[0] < $x0; $x1 = $_->[0] if $_->[0] > $x1; $y0 = $_->[1] if $_->[1] < $y0; $y1 = $_->[1] if $_->[1] > $y1; $z0 = $_->[2] if $_->[2] < $z0 }
    my $hw = ($x1 - $x0) / 2;
    # bout du vehicule a hauteur de feu, vers les cotes : y extreme des sommets de cette tranche
    my $bout = sub { my ($z, $sg) = @_; my $b; for (@p) { next unless abs($_->[2] - $z) < 0.15 && abs($_->[0]) > $hw - 0.55 && abs($_->[0]) < $hw - 0.05;
            $b = $_->[1] if !defined $b || $sg * $_->[1] > $sg * $b } $b // ($sg > 0 ? $y1 : $y0) };
    my ($yf, $yr) = ($bout->($zf, -1), $bout->($zr, 1)); my $lx = sprintf '%.2f', $hw - 0.28; my $lxr = sprintf '%.2f', $hw - 0.31;
    merge($v, "$PR/$n.PSI", "AUTOROUTE_V_$n");
    # verres (phares 30 x 6 x 15 cm, feux arriere 48 x 6 x 20 cm), au bout du vehicule, a moitie hors de la carrosserie
    for my $k ([F => $yf - 0.02, $zf, 'BLC', $lx], [R => $yr + 0.02, $zr, 'RGE', $lxr]) { my ($tag, $y, $z, $mat, $lx) = @$k; my $b = "$TMP/v_${n}_$tag.p3d";
        poser("$TMP/verre_$tag.p3d", $b, sprintf('--s %.3f --lat -%s,%s --z %.3f', 30 + $y, $lx, $lx, $z));
        merge($b, "$TMP/LP_$mat.PSI", "AUTOROUTE_${tag}_$n") }
    printf $o "%s %s %s %s %.3f %.3f %.3f %.2f %d\n", $n, map({ "$D/TARMAC_LARGE/AUTOROUTE_${_}_$n.PSI" } qw(V F R)), $yf, $yr, $hw, $zf, $w;
    printf "vehicule %-8s : %.2f x %.2f m, phares en y = %.2f (z %.2f), feux en y = %.2f, sol z = %.2f\n", $n, 2 * $hw, $y1 - $y0, $yf, $zf, $yr, $z0;
}
close $o;
