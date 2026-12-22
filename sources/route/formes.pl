#!/usr/bin/perl
# Formes neuves du décor de GhostRider (tunnel et sa montagne, passages couverts, portiques, ponts,
# immeubles, arches lumineuses), d'après un modèle 3D de référence. Depuis la racine de tt3-decomp (appelé par construire.sh) :
#   perl -I ROUTE formes.pl TRACE.TXT RELIEF.TXT MOD/WIN32/GRAPH TMP
# Écrit TMP/fm_<troncon>_<materiau>.p3d (repère de l'objet porteur du tronçon, à fusionner par p3dmerge.pl),
# TMP/formes.txt ("troncon|p3d|materiau"), TMP/formes_lumieres.txt ("x y z couleur intensité portée"),
# et les matériaux lumineux (PMA, PTX) dans le mod.
# P3D : la géométrie d'un modèle du jeu sert de gabarit (blocs et flux) ; sommets, normales (demi-flottants),
# tangentes (3 octets signés / 127), UV (entiers / 4096) et triangles (sens direct = face visible) sont écrits ici.
use strict; use warnings; use Zones;
my ($TR, $GR, $MG, $TMP, $GJ) = @ARGV; die "usage: $0 TRACE RELIEF MOD/WIN32/GRAPH TMP [RELIEF_JEU]\n" unless $TMP;   # RELIEF_JEU : sol de terre (v24)
my $PR = 'out/WIN32/GRAPH/TRACKS/COMMON/PROPS'; my $DP = 'DATA:/GRAPH/TRACKS/COMMON/PROPS/PMA';
my $PI = 3.14159265358979; my $SEG = $Zones::SEG; my ($TA, $TB, $TV, $SR, $SW) = ($Zones::TA, $Zones::TB, $Zones::TV, $Zones::SR, $Zones::SW);
srand(18);

# --- axe et relief
my @T; open(my $f, '<', $TR) or die "$TR: $!\n"; while (<$f>) { next if /^#/; my @v = split; $T[$v[0]] = [@v[1 .. 6]] } close $f;
sub at { my $s = shift; $s = 0 if $s < 0; $s = $#T - 1e-6 if $s >= $#T; my $i = int $s; my $t = $s - $i; my ($a, $b) = @T[$i, $i + 1];
    (map({ $a->[$_] + $t * ($b->[$_] - $a->[$_]) } 0 .. 2), ($a->[3] + $t * ($b->[3] - $a->[3])) * $PI / 180, $a->[5] + $t * ($b->[5] - $a->[5])) }
my %R; open($f, '<', $GR) or die "$GR: $!\n"; my ($C, $x0, $y0) = (split ' ', scalar <$f>)[1 .. 3]; while (<$f>) { my ($i, $j, $z) = split; $R{"$i $j"} = $z } close $f;
sub sol { my ($x, $y) = @_; my ($sw, $sz) = (0, 0); my ($ci, $cj) = (int(($x - $x0) / $C), int(($y - $y0) / $C));
    for my $n (3, 8) { for my $di (-$n .. $n) { for my $dj (-$n .. $n) { my $z = $R{ ($ci + $di) . ' ' . ($cj + $dj) } // next;
        my $d = (($ci + $di + 0.5) * $C + $x0 - $x)**2 + (($cj + $dj + 0.5) * $C + $y0 - $y)**2; my $w = 1 / ($d + 1); $sw += $w; $sz += $w * $z } } last if $sw } $sw ? $sz / $sw : 0 }
# (abscisse, droite, hauteur) -> monde ; dévers seulement sur le tablier (|r| <= 17)
sub W { my ($s, $r, $h, $plat) = @_; my ($x, $y, $z, $c, $e) = at($s); my $q = $plat ? 0 : $r > 17 ? 17 : $r < -17 ? -17 : $r; [$x + $r * sin $c, $y - $r * cos $c, $z + $h + $q * $e] }
sub dirs { my (undef, undef, undef, $c) = at(shift); ([sin $c, -cos $c, 0], [cos $c, sin $c, 0]) }      # droite, avant
sub ss { my ($x, $a, $b) = @_; my $u = ($x - $a) / ($b - $a); $u = 0 if $u < 0; $u = 1 if $u > 1; $u * $u * (3 - 2 * $u) }
sub alea { my $v = sin($_[0] * 12.9898 + $_[1] * 78.233 + ($_[2] // 0) * 37.719) * 43758.5453; 2 * ($v - POSIX::floor($v)) - 1 } use POSIX ();
sub sub3 { [map { $_[0][$_] - $_[1][$_] } 0 .. 2] } sub dot { $_[0][0] * $_[1][0] + $_[0][1] * $_[1][1] + $_[0][2] * $_[1][2] }
sub cross { my ($a, $b) = @_; [$a->[1] * $b->[2] - $a->[2] * $b->[1], $a->[2] * $b->[0] - $a->[0] * $b->[2], $a->[0] * $b->[1] - $a->[1] * $b->[0]] }
sub unit { my $v = shift; my $l = sqrt dot($v, $v); $l < 1e-9 ? [0, 0, 1] : [map { $_ / $l } @$v] }

# --- matériaux : [gabarit P3D, PMA cherché dans son PSI, PMA utilisé, mètres par motif]
my %M = (beton => ['CONCRETESMALLWALL02A', 'CONCRETEWALL01A', 'CONCRETEWALL01A', 3], brique => ['BRICKWALL01A', 'BRICKWALLBODY01A', 'BRICKWALLBODY01A', 1.6],
         metal => ['CONCRETESMALLWALL02B', 'METALWALL01A', 'METALWALL01A', 2], roche => ['STONETOWER01A', 'STONETOWER01A', 'GHOST_ROCHE_A', 5]);
sub slurp { my $f = shift; open(my $h, '<:raw', $f) or die "$f: $!\n"; local $/; my $d = <$h>; $d } sub spit { my ($f, $d) = @_; open(my $h, '>:raw', $f) or die "$f: $!\n"; print $h $d; close $h }
{ my $x = slurp("$PR/PMA/STONETOWER01A.PMA"); ($x =~ s/STONETOWER01A/GHOST_ROCHE_A/) == 1 && ($x =~ s/T_STONEWALL04A_([DMN])\.PTX/T_ROCKMOSSY01A_$1.PTX/g) == 3 or die "STONETOWER01A.PMA inattendu\n"; spit("$MG/TRACKS/COMMON/PROPS/PMA/GHOST_ROCHE_A.PMA", $x) }   # mêmes longueurs
# v24-v25 : matériaux tuilés du sol (copies de STONETOWER01A, textures TILEABLES ; noms de 13 lettres, longueur des chemins recalculée)
for (['herbe', 'GHOST_HERBE_A', 'T_GRASS01A', 10], ['labour', 'GHOST_LABOUR', 'T_SOIL05A', 6], ['bitume', 'GHOST_BITUME', 'T_TARMAC01A', 6]) { my ($m, $nm, $tx, $k) = @$_; $nm .= '_' x (13 - length $nm);
  my $x = slurp("$PR/PMA/STONETOWER01A.PMA"); ($x =~ s/STONETOWER01A/$nm/) == 1 && ($x =~ s/\x38\0\0\0(DATA:\/GRAPH\/TRACKS\/COMMON\/TILEABLES\/)T_STONEWALL04A_([DMN])\.PTX/my $t = "$1${tx}_$2.PTX"; pack('V', length $t) . $t/ge) == 3 or die "STONETOWER01A.PMA inattendu\n";
  spit("$MG/TRACKS/COMMON/PROPS/PMA/$nm.PMA", $x); $M{$m} = ['STONETOWER01A', 'STONETOWER01A', $nm, $k] }
# v25 : eau du lac : matériau de rivière du jeu (shader WATERSTREAM), gabarit RIVER.P3D
$M{eau} = ['RIVER', 'RIVER_SLOW', 'RIVER_SLOW', 20, 0, 'PROPS/RAILCLONES/RIVER', 'RIVER_SLOW', 'DATA:/GRAPH/PROPS/RAILCLONES/RIVER/PMA/RIVER_SLOW.PMA'];
die "RELIEF_JEU manquant (sol de terre, v24)\n" unless $GJ; require Terre; Terre::init($TR, $GJ);
# lumineux : copies du verre de lampadaire d'autoroute (AUTOROUTE_LAMPADR), couleur et éclat
my $L0 = slurp("$MG/TRACKS/COMMON/PROPS/PMA/AUTOROUTE_LAMPADR.PMA");
for (['neon', 'NEONBLC', 'GRNEO_D', 'dcebff', 7], ['orange', 'LORANGE', 'GRORA_D', 'ffa038', 9], ['bleu', 'BLEUNUI', 'GRBLE_D', '1030ff', 9], ['anneau', 'ANNEAU0', 'GRANN_D', 'ffb030', 7],
     ['fenetre', 'FENETRE', 'GRFEN_D', 'ffd090', 1.5], ['panbleu', 'PANBLEU', 'GRPBL_D', '0c50d0', 1.2], ['panblanc', 'PANBLAN', 'GRPBC_D', 'f0f6ff', 1.5], ['rouge', 'ROUGEAV', 'GRRGE_D', 'ff1408', 12]) {
    my ($m, $nm, $tex, $rgb, $em) = @$_; my $x = $L0; ($x =~ s/AUTOROUTE_LAMPADR/AUTOROUTE_$nm/) == 1 && ($x =~ s/FEULP_D/$tex/) == 1 && ($x =~ s/(EmissiveRangeMax1\x05\0\0\0)..../$1 . pack('f<', $em)/se) == 1 or die "AUTOROUTE_LAMPADR inattendu\n";
    spit("$MG/TRACKS/COMMON/PROPS/PMA/AUTOROUTE_$nm.PMA", $x); system("perl tools/ptxfill.pl '$PR/TEXTURES/LIGHT_D.PTX' '$MG/TRACKS/COMMON/PROPS/TEXTURES/$tex.PTX' $rgb >/dev/null") == 0 or die "ptxfill\n";
    $M{$m} = ['LIGHTPOLE07C', 'LIGHTPOLEGLASS07A', "AUTOROUTE_$nm", 1, 1] }

# --- accumulation des quadrilatères : $Q{troncon}{materiau} = [[4 points, 4 normales, 4 uv], ...]
my %Q; my $NQ = 0;
sub quad { my ($m, $s, $p, $n, $uv) = @_;                     # points en monde dans l'ordre du tour ; n : une normale ou quatre ; face tournée vers n
    my $i = int($s / $SEG); $i = 0 if $i < 0; $i = $Zones::NT - 1 if $i >= $Zones::NT; my @n = ref $n->[0] ? @$n : ($n) x 4; my $g = cross(sub3($p->[2], $p->[0]), sub3($p->[3], $p->[1]));
    my $k = $M{$m}[3]; $uv //= do { my $a = sqrt dot(sub3($p->[1], $p->[0]), sub3($p->[1], $p->[0])); my $b = sqrt dot(sub3($p->[3], $p->[0]), sub3($p->[3], $p->[0])); [[0, 0], [$a, 0], [$a, $b], [0, $b]] };
    my @uv = map { [$_->[0] / $k, $_->[1] / $k] } @$uv; @uv = ([0.5, 0.5]) x 4 if $M{$m}[4];
    # plus de 6 motifs : coupé en deux (UV en 16 bits, limitées à +-8)
    for my $z ([0, 1, 3, 2], [0, 3, 1, 2]) { my ($a, $b, $c, $d) = @$z;       # côtés a-b et c-d
        my $e = 0; for my $x ([$a, $b], [$c, $d]) { for (0, 1) { my $v = abs($uv[$x->[0]][$_] - $uv[$x->[1]][$_]); $e = $v if $v > $e } } next if $e <= 6;
        my $mi = sub { my ($x, $y) = @_; [map { ($x->[$_] + $y->[$_]) / 2 } 0 .. $#$x] }; my ($pm, $pn, $um, $un) = ($mi->(@$p[$a, $b]), $mi->(@$p[$c, $d]), $mi->(@$uv[$a, $b]), $mi->(@$uv[$c, $d]));
        my ($n1, $n2) = ($mi->(@n[$a, $b]), $mi->(@n[$c, $d])); my (@p1, @p2, @u1, @u2, @n1, @n2); @p1 = @p2 = @$p; @u1 = @u2 = @$uv; @n1 = @n2 = @n;
        @p1[$b, $d] = ($pm, $pn); @u1[$b, $d] = ($um, $un); @n1[$b, $d] = ($n1, $n2); @p2[$a, $c] = ($pm, $pn); @u2[$a, $c] = ($um, $un); @n2[$a, $c] = ($n1, $n2);
        quad($m, $s, \@p1, \@n1, \@u1); quad($m, $s, \@p2, \@n2, \@u2); return }
    for my $c (0, 1) { my $o = POSIX::floor((sort { $a <=> $b } map { $_->[$c] } @uv)[0]); $_ = [$c ? ($_->[0], $_->[1] - $o) : ($_->[0] - $o, $_->[1])] for @uv }
    my @o = dot($g, $n[0]) < 0 ? (3, 2, 1, 0) : (0 .. 3); push @{ $Q{$i}{$m} }, [[@$p[@o]], [@n[@o]], [@uv[@o]]]; $NQ++ }
sub bande { my ($m, $s0, $s1, $prof, %o) = @_;                # extrude un profil [[droite, haut]...] ; normale à gauche du sens du profil (gauche -> droite : vers le haut)
    my $pas = $o{pas} // 5; my $off = $o{off} // sub { 0 }; my $hs = $o{hs} // sub { $_[1] }; my $n = int(($s1 - $s0) / $pas + 0.999) || 1; my $v = 0;
    for my $j (0 .. $#$prof - 1) { my ($a, $b) = @$prof[$j, $j + 1]; my $l = sqrt(($b->[0] - $a->[0])**2 + ($b->[1] - $a->[1])**2);
        for my $i (0 .. $n - 1) { my ($sa, $sb) = map { $s0 + ($s1 - $s0) * $_ / $n } $i, $i + 1; my ($oa, $ob) = ($off->($sa), $off->($sb));
            my ($ha0, $ha1, $hb0, $hb1) = ($hs->($sa, $a->[1]), $hs->($sa, $b->[1]), $hs->($sb, $a->[1]), $hs->($sb, $b->[1])); next if abs($ha0 - $ha1) + abs($hb0 - $hb1) < 1e-3 && abs($a->[0] - $b->[0]) < 1e-6;
            my ($R) = dirs(($sa + $sb) / 2); my $nr = -($ha1 - $ha0 + $hb1 - $hb0) / 2; my $nh = $b->[0] - $a->[0]; my $N = unit([$nr * $R->[0], $nr * $R->[1], $nh]);
            my ($va, $vb) = $nh ** 2 > $nr ** 2 ? ($v, $v + $l) : (undef, undef); my @uv = defined $va ? ([$sa, $va], [$sb, $va], [$sb, $vb], [$sa, $vb]) : ([$sa, $ha0], [$sb, $hb0], [$sb, $hb1], [$sa, $ha1]);
            quad($m, ($sa + $sb) / 2, [W($sa, $a->[0] + $oa, $ha0), W($sb, $a->[0] + $ob, $hb0), W($sb, $b->[0] + $ob, $hb1), W($sa, $b->[0] + $oa, $ha1)], $N, \@uv) } $v += $l } }
sub rect { my ($a, $b, $c, $d) = @_; [[$a, $c], [$a, $d], [$b, $d], [$b, $c], [$a, $c]] }
sub boite { my ($m, $s, $r0, $r1, $h0, $h1, $lg, %o) = @_; ($r0, $r1) = ($r1, $r0) if $r0 > $r1;       # boîte droite, faces o{faces} (g d a r h b)
    my ($R, $F) = dirs($s); my $rm = ($r0 + $r1) / 2; my $c = W($s, $rm, 0, $o{plat}); my $P = sub { my ($i, $j, $k) = @_; my ($dr, $h, $a) = (($i ? $r1 : $r0) - $rm, $j ? $h1 : $h0, ($k ? 0.5 : -0.5) * $lg); [$c->[0] + $R->[0] * $dr + $F->[0] * $a, $c->[1] + $R->[1] * $dr + $F->[1] * $a, $c->[2] + $h] };
    my $neg = sub { [map { -$_ } @{ $_[0] }] }; my $fc = $o{faces} // 'gdarhb'; my $nc = $M{$m}[4] ? 1 : int(($h1 - $h0) / 18) + 1;        # faces hautes découpées (UV limitées à +-8)
    my %fa = (g => [$neg->($R), [0, 0], [0, 1]], d => [$R, [1, 0], [1, 1]], a => [$F, [0, 1], [1, 1]], r => [$neg->($F), [0, 0], [1, 0]]);
    for my $q (qw(g d a r)) { next unless index($fc, $q) >= 0; my ($n, $u, $v) = @{ $fa{$q} };
        for my $i (0 .. $nc - 1) { my @l = map { my $t = $_; my ($a, $b) = ($P->($u->[0], 0, $u->[1]), $P->($v->[0], 0, $v->[1])); ([@$a[0, 1], $c->[2] + $h0 + ($h1 - $h0) * $t], [@$b[0, 1], $c->[2] + $h0 + ($h1 - $h0) * $t]) } $i / $nc, ($i + 1) / $nc;
            quad($m, $s, [@l[0, 1, 3, 2]], $n) } }
    quad($m, $s, [$P->(0, 1, 0), $P->(1, 1, 0), $P->(1, 1, 1), $P->(0, 1, 1)], [0, 0, 1]) if index($fc, 'h') >= 0;
    quad($m, $s, [$P->(0, 0, 0), $P->(1, 0, 0), $P->(1, 0, 1), $P->(0, 0, 1)], [0, 0, -1]) if index($fc, 'b') >= 0 }
sub arc { my ($m, $s, $cx, $hb, $a, $b, $ep, $lg, $n, $t0, $t1) = @_; $t0 //= 0; $t1 //= 180; my @p;    # arc elliptique de section ep x lg
    my ($R, $F) = dirs($s); for my $i (0 .. $n) { my $t = ($t0 + ($t1 - $t0) * $i / $n) * $PI / 180; push @p, [cos $t, sin $t] }
    for my $i (0 .. $n - 1) { my ($u, $v) = @p[$i, $i + 1]; my $P = sub { my ($q, $k, $d) = @_; my $w = W($s, $cx + ($a + $k) * $q->[0], $hb + ($b + $k) * $q->[1]); [$w->[0] + $F->[0] * $d, $w->[1] + $F->[1] * $d, $w->[2]] }; my $e = $lg / 2;
        my $o = [($u->[0] + $v->[0]) / 2, ($u->[1] + $v->[1]) / 2]; my $no = [$R->[0] * $o->[0], $R->[1] * $o->[0], $o->[1]]; my $ni = [map { -$_ } @$no];
        quad($m, $s, [$P->($u, 0, -$e), $P->($u, 0, $e), $P->($v, 0, $e), $P->($v, 0, -$e)], $ni); quad($m, $s, [$P->($u, $ep, -$e), $P->($u, $ep, $e), $P->($v, $ep, $e), $P->($v, $ep, -$e)], $no);
        quad($m, $s, [$P->($u, 0, $_ * $e), $P->($u, $ep, $_ * $e), $P->($v, $ep, $_ * $e), $P->($v, 0, $_ * $e)], [$_ * $F->[0], $_ * $F->[1], 0]) for -1, 1 } }
my @LUM; sub lumiere { my ($s, $r, $h, $col, $int, $rad) = @_; push @LUM, sprintf '%.2f %.2f %.2f %s %g %g', @{ W($s, $r, $h) }, $col, $int, $rad }

# ===== tunnel (la course roule à gauche, r < 0 ; modèle de référence, circulation à droite, est donc en miroir)
my ($IN, $EX, $HW, $CE) = (0.35, 15.3, 3.0, 6.6);            # cloison centrale, paroi, haut du muret, plafond du caisson
my $TL = $EX - $IN; my $EL = 17;                            # largeur d'un tube, élargissement de la grotte
sub elarg { my $s = shift; $s < $SW || $s > $SR ? 0 : $EL * ss($s, $SW, $SR - 40) }
# voûte irrégulière : de r0 (signe q) sur la largeur l(s), hauteur h(s) ; normales vers l'intérieur
sub voute { my ($s0, $s1, $q, $r0, $l, $h, $gr, $off) = @_; $off //= sub { 0 }; my $n = int(($s1 - $s0) / 4 + 0.999); my $K = 14; my @g;
    for my $i (0 .. $n) { my $s = $s0 + ($s1 - $s0) * $i / $n; my ($w, $hh) = ($l->($s), $h->($s));
        for my $k (0 .. $K) { my $a = $PI * $k / $K; my $j = $k == 0 || $k == $K || $i == 0 || $i == $n ? 0 : $gr * alea($i, $k, $q + $s0);
            $g[$i][$k] = W($s, $q * ($r0 + $w / 2 + ($w / 2 + $j * 0.6) * cos $a) + $off->($s), $HW + ($hh - $HW + $j) * (sin($a) < 0 ? 0 : sin $a)**0.8) } }
    my @N; for my $i (0 .. $n) { my $s = $s0 + ($s1 - $s0) * $i / $n; my $c = W($s, $q * ($r0 + $l->($s) / 2) + $off->($s), $HW);
        for my $k (0 .. $K) { my ($ia, $ib, $ka, $kb) = ($i ? $i - 1 : 0, $i < $n ? $i + 1 : $n, $k ? $k - 1 : 0, $k < $K ? $k + 1 : $K);
            my $v = unit(cross(sub3($g[$ib][$k], $g[$ia][$k]), sub3($g[$i][$kb], $g[$i][$ka]))); $v = [map { -$_ } @$v] if dot($v, sub3($c, $g[$i][$k])) < 0; $N[$i][$k] = $v } }
    for my $i (0 .. $n - 1) { my $s = $s0 + ($s1 - $s0) * ($i + 0.5) / $n; my $u = 4 * $i; for my $k (0 .. $K - 1) { my $v = 1.6 * $k;
        quad('roche', $s, [$g[$i][$k], $g[$i + 1][$k], $g[$i + 1][$k + 1], $g[$i][$k + 1]], [$N[$i][$k], $N[$i + 1][$k], $N[$i + 1][$k + 1], $N[$i][$k + 1]], [[$u, $v], [$u + 4, $v], [$u + 4, $v + 1.6], [$u, $v + 1.6]]) } } }
sub paroi { my ($m, $s0, $s1, $r, $vers, $h0, $h1, %o) = @_; bande($m, $s0, $s1, $vers > 0 ? [[$r, $h1], [$r, $h0]] : [[$r, $h0], [$r, $h1]], %o) }   # mur vertical face vers +r ou -r
for my $q (-1, 1) {
    paroi('beton', $TA, $TV, $q * $IN, $q, 0, $CE); paroi('beton', $TA, $TV, $q * $EX, -$q, -0.3, $CE);
    bande('beton', $TA, $TV, $q > 0 ? [[$EX, $CE], [$IN, $CE]] : [[-$IN, $CE], [-$EX, $CE]]);
    for (my $s = $TA + 5; $s < $TV; $s += 10) { boite('beton', $s, $q * $IN, $q * $EX, $CE - 0.4, $CE, 0.6, faces => 'arb') }
    paroi('beton', $TV, $TB, $q * $IN, $q, 0, $HW + 0.05);
    for my $z ($q < 0 ? ([$TV, $SW], [$SR, $TB]) : [$TV, $TB]) { paroi('beton', @$z, $q * $EX, -$q, -0.3, $HW + 0.05); voute(@$z, $q, $IN, sub { $TL }, sub { 8.2 }, 0.35) }
    boite('beton', $TV, $q * $IN, $q * $EX, $CE, 9.4, 0.5, faces => 'ar');
    for (my $s = $TA + 8; $s < $TV - 2; $s += 16) { boite('orange', $s, $q * $_ - 0.3, $q * $_ + 0.3, $CE - 0.55, $CE - 0.42, 1.2) for 4.5, 11.5 }
    for (my $s = $TV + 6; $s < $TB - 4; $s += 12) { next if $q < 0 && abs($s - $SR) < 5; my $w = $q < 0 ? elarg($s) : 0;
        for my $r (5, 11 + $w * 0.9) { boite('neon', $s, $q * $r - 0.11, $q * $r + 0.11, 5.95, 6.07, 3.4); boite('metal', $s, $q * $r - 0.03, $q * $r + 0.03, 6.07, 7.4, 0.06, faces => 'gdar') } }
    for (my $s = $TA + 12; $s < $TB; $s += 36) { my $cav = $q < 0 && $s > $SR - 130 && $s < $SR; my $col = $s < $TV ? '1;0.62;0.25;1' : $cav ? '0.15;0.3;1;1' : '0.8;0.9;1;1';
        lumiere($s, $q * 7.8, 5.6, $col, $cav ? 45 : 26, 24); lumiere($s, -22, 6.5, $col, 45, 26) if $cav }
    for (my $s = $TV + 60; $s < $TB - 40; $s += 150) { my $a = $q * ($IN + 0.02); boite('panblanc', $s, $a, $a + $q * 0.35, 1.1, 2.6, 1.8); boite('panbleu', $s, $a, $a + $q * 0.4, 2.65, 2.95, 2) }      # postes d'appel
    for my $s ($TA + 90, $TV + 140, $TV + 330, $SR - 270, $SR + 120, $SR + 330, $SR + 520) { panneaux($s, $q, 4.95, 5.85, 3.2, 8.6) } }
# panneaux bleus à barres blanches (textes illisibles dans la vidéo), face aux véhicules de la chaussée q
sub panneaux { my ($s, $q, $h0, $h1, @r) = @_; my $av = $q < 0 ? -1 : 1; my $H = $h1 - $h0;
    for my $r (@r) { boite('panbleu', $s, $q * $r, $q * ($r + 4.6), $h0, $h1, 0.14);
        boite('panblanc', $s + $av * 0.1, $q * ($r + 2.3) - 1.8, $q * ($r + 2.3) + 1.2, $h0 + $H * $_->[0], $h0 + $H * $_->[1], 0.06) for $H > 1.2 ? ([0.58, 0.76], [0.24, 0.4]) : [0.4, 0.62] } }
# grotte bleue : sol et paroi qui s'écartent à gauche, voûte qui monte, arcs bleus
{ my $l = sub { $TL + elarg(shift) }; my $h = sub { 8.2 + 3.2 * ss($_[0], $SW, $SR - 40) };
  paroi('beton', $SW, $SR, -$EX, 1, -0.3, $HW + 0.05, off => sub { -elarg(shift) }); voute($SW, $SR, -1, $IN, $l, $h, 0.4);
  for (my $s = $SW; $s < $SR - 0.1; $s += 5) { my $b = $s + 5; quad('beton', $s + 2.5, [W($s, -14.8, -0.02), W($b, -14.8, -0.02), W($b, -$EX - elarg($b - 0.001), -0.02), W($s, -$EX - elarg($s), -0.02)], [0, 0, 1], [[$s, 0], [$b, 0], [$b, 1 + elarg($b - 0.001)], [$s, 1 + elarg($s)]]) }
  for my $k (0 .. 5) { my $s = $SR - 125 + 22 * $k; my $w = $l->($s); arc('bleu', $s, -$IN - $w / 2, $HW, $w / 2 * 0.95, ($h->($s) - $HW) * 0.9, 0.16, 1.4, 22, 18, 162) } }
# façade à deux ouvertures rondes cerclées de lumière ; la seconde donne sur une bretelle de sortie (fermée par la glissière)
my ($HC, $R2) = (0.9, 5.6); my ($R1, $C1) = ($TL / 2 + 0.3, $IN + $TL / 2); my $C2 = $C1 + $R1 + $R2 + 0.9;
sub ouverture { my $d = shift; for ([$C1, $R1], [$C2, $R2]) { return $HC + sqrt($_->[1]**2 - ($d - $_->[0])**2) if abs($d - $_->[0]) < $_->[1] } -0.3 }
for (my $d = $IN; $d < $EX + $EL + 0.5; $d += 0.3) { my $o = ouverture($d + 0.15); boite('roche', $SR, -$d - 0.3, -$d, $o, 12, 1, faces => 'arb') }
arc('anneau', $SR - 0.65, -$C1, $HC, $R1 - 0.1, $R1 - 0.1, 0.45, 0.4, 34); arc('anneau', $SR - 0.65, -$C2, $HC, $R2 - 0.1, $R2 - 0.1, 0.45, 0.4, 26);
boite('panbleu', $SR - 0.7, -$C2 - 9.2, -$C2 - 6.4, 2.2, 5, 0.15);
for my $k (0 .. 11) { my $s = $SR - 8 - 6 * $k; my $w = 2.6 * (1 - $k / 14); boite('panblanc', $s, -$EX - 1 - $w, -$EX - 1, -0.02, 0.01, 0.8, faces => 'h') }      # zébra
{ my $lg = 110; my $o = sub { -$C2 - 26 * (($_[0] - $SR) / $lg)**2 }; my @z = ($SR, $SR + $lg);
  bande('beton', @z, [[-5.2, -0.02], [5.2, -0.02]], off => $o); paroi('beton', @z, -5.2, 1, -0.1, $HW + 0.05, off => $o); paroi('beton', @z, 5.2, -1, -0.1, $HW + 0.05, off => $o);
  voute(@z, -1, -5.2, sub { 10.4 }, sub { 6.4 }, 0.2, $o); boite('roche', $z[1], $o->($z[1]) - 6, $o->($z[1]) + 6, -0.3, 7, 0.6, faces => 'r');
  for (my $s = $SR + 6; $s < $z[1] - 4; $s += 12) { boite('neon', $s, $o->($s) + $_ - 0.1, $o->($s) + $_ + 0.1, 5.1, 5.22, 3) for -2.4, 2.4 } lumiere($SR + 30, $o->($SR + 30), 4.8, '0.8;0.9;1;1', 26, 24) }
# têtes de tunnel : fronton légèrement bombé, pilier central
for my $s ($TA - 0.6, $TB + 0.6) { for my $i (0 .. 37) { my ($a, $b) = (-19 + $i, -18 + $i); my $m = ($a + $b) / 2; my $o = abs($m) < $EX; boite('beton', $s, $a, $b, $o ? ($s < $TV ? 6.5 : 7.6) : -4, 10.2 + 1.5 * (1 - ($m / 19)**2), 1.6, faces => $o ? 'arhb' : 'gdarh') }
    boite('beton', $s, -0.55, 0.55, 0, 8, 1.6) }
for my $q (-1, 1) { boite('beton', $TB + 0.6, $q * ($EX - 2.2), $q * ($EX + 0.3), 4.6, 8, 1.6) }
# fronton : bandeau lumineux au-dessus des ouvertures, projecteurs devant
for ([$TA - 1.5, -1, 'orange', '1;0.62;0.25;1'], [$TB + 1.5, 1, 'neon', '0.8;0.9;1;1']) { my ($s, $av, $m, $col) = @$_; for my $q (-1, 1) { boite($m, $s, $q * 1.2, $q * ($EX - 0.4), 7.95, 8.15, 0.12); lumiere($s + $av * 5, $q * 7.8, 12.5, $col, 40, 26) } }
# montagne : sommet au-dessus du tunnel, épaules qui redescendent en murs de soutènement puis en remblai jusqu'au relief du jeu
my ($MU, $TAL) = ($Zones::MUR, $Zones::TALUS);
sub sommet { my ($s, $sg) = @_; my $z = (at($s))[2]; my $d = $s < $TA ? $TA - $s : $s > $TB ? $s - $TB : 0;      # altitude du plateau
    return $z + 9.4 + 7 * ss(($s - $TA < $TB - $s ? $s - $TA : $TB - $s), 0, 120) if !$d; return $z + 9.4 + (-12 - 0) * ss($d, 0, $MU) if $d < $MU; my $t = ss($d, $MU, $TAL); ($z - 2.6) * (1 - $t) + ($sg - 6) * $t }
sub montagne { my ($s, $r) = @_; my $w = W($s, $r, 0, 1); my $g = sol(@$w[0, 1]); my $z = sommet($s, $g); my $dans = $s >= $TA && $s <= $TB; my $a = abs $r;
    my $pl = 24 + ($r < 0 && $dans ? 44 * ss($s, $SW - 60, $SW + 60) * (1 - ss($s, $SR + 130, $SR + 220)) : 0); my $t = ss($a, $pl, $pl + 105); my $b = $a > $pl + 2 ? 1 : 0;
    my $h = $z * (1 - $t) + ($g - 4) * $t; $h += 5 * sin($s / 31 + $r / 23) * cos($r / 17 - $s / 53) * ss($a, $pl, $pl + 30) * (1 - ss($a, $pl + 70, $pl + 105)); 
    if (!$dans && $a < 16.5) { my $m = (at($s))[2] - 2.6; $h = $m if $h > $m } $h += 2 + 1.5 * sin($s / 23 + $r / 9) if $dans && $s > $TA + 30 && $s < $TB - 30 && $a < $pl; [@$w[0, 1], $h] }
{ my $pas = 10; my @r = (-175, -150, -130, -112, -96, -82, -70, -60, -50, -41, -33, -27, -22, -18, -16.6, -16.4, 0, 16.4, 16.6, 18, 22, 27, 33, 41, 50, 60, 70, 82, 96, 112, 130);
  for my $z ([$TA - $TAL, $TA - 0.01], [$TA, $TB], [$TB + 0.01, $TB + $TAL]) { my $n = int(($z->[1] - $z->[0]) / $pas) || 1; my (@g, @N);
      for my $i (0 .. $n) { my $s = $z->[0] + ($z->[1] - $z->[0]) * $i / $n; $g[$i] = [map { montagne($s, $_) } @r] }
      for my $i (0 .. $n) { for my $k (0 .. $#r) { my ($ia, $ib, $ka, $kb) = ($i ? $i - 1 : 0, $i < $n ? $i + 1 : $n, $k ? $k - 1 : 0, $k < $#r ? $k + 1 : $#r); my $v = unit(cross(sub3($g[$ib][$k], $g[$ia][$k]), sub3($g[$i][$kb], $g[$i][$ka]))); $v = [map { -$_ } @$v] if $v->[2] < 0; $N[$i][$k] = $v } }
      for my $i (0 .. $n - 1) { my $s = $z->[0] + ($z->[1] - $z->[0]) * ($i + 0.5) / $n; for my $k (0 .. $#r - 1) { my $u = $pas * $i;
          quad('roche', $s, [$g[$i][$k], $g[$i + 1][$k], $g[$i + 1][$k + 1], $g[$i][$k + 1]], [$N[$i][$k], $N[$i + 1][$k], $N[$i + 1][$k + 1], $N[$i][$k + 1]], [map { [$_->[0] / 2, $_->[1] / 2] } [$u, $r[$k]], [$u + $pas, $r[$k]], [$u + $pas, $r[$k + 1]], [$u, $r[$k + 1]]]) } } } }
# murs de soutènement : béton à l'entrée, brique à la sortie (modèle de référence), couronnement en béton
for my $z (['beton', $TA - $MU, $TA - 1.4], ['brique', $TB + 1.4, $TB + $MU]) { my ($m, $a, $b) = @$z; my $h = sub { my ($s, $k) = @_; my $t = sommet($s, 0) - (at($s))[2] + 0.4; $t = -0.5 if $t < -0.5; $k ? $t + ($k > 1 ? 0.35 : 0) : -3 };
    for my $q (-1, 1) { my $f = sub { my $k = $_[1]; $h->($_[0], $k) }; bande($m, $a, $b, $q < 0 ? [[-16.1, 1], [-16.1, 0]] : [[16.1, 0], [16.1, 1]], hs => $f);
        bande('beton', $a, $b, [[$q * 16.35 - 0.25, 1], [$q * 16.35 - 0.25, 2], [$q * 16.35 + 0.25, 2], [$q * 16.35 + 0.25, 1]], hs => $f) } }

# ===== passages couverts : dalle, piliers, plafonniers orange
for my $z (@Zones::PASSAGES) { my ($a, $b) = @$z; bande('beton', $a, $b, rect(-16.8, 16.8, 6.6, 7.6));
    boite('beton', $_, -16.8, 16.8, 6.2, 8, 0.8) for $a, $b;
    for (my $s = $a + 6; $s < $b; $s += 12) { boite('beton', $s, $_ - 0.45, $_ + 0.45, -1, 6.6, 0.9, faces => 'gdar') for -16, 16; boite('beton', $s, -0.28, 0.28, 0, 6.6, 1.2, faces => 'gdar');
        boite('orange', $s + 6, $_ - 0.45, $_ + 0.45, 6.46, 6.59, 1) for -11, -4.5, 4.5, 11 }
    for (my $s = $a + 15; $s < $b; $s += 30) { lumiere($s, $_, 6.2, '1;0.62;0.25;1', 28, 24) for -7.5, 7.5 } }
# ===== portiques de signalisation, dans les deux sens
my $npo = 0; for my $s (@Zones::PORTIQUES) { boite('metal', $s, $_ - 0.2, $_ + 0.2, -0.8, 8.3, 0.4, faces => 'gdarh') for -15.7, 15.7; boite('metal', $s, -15.7, 15.7, $_, $_ + 0.25, 0.3) for 6.5, 8.05;
    for (my $r = -14; $r <= 14; $r += 2) { boite('metal', $s, $r - 0.05, $r + 0.05, 6.7, 8.1, 0.1, faces => 'gdar') } panneaux($s + 0.3, 1, 5.9, 8.5, 2, 8.4);
    if ($npo++ % 2) { panneaux($s - 0.3, -1, 5.9, 8.5, 8.4); boite('metal', $s - 0.3, -2, -6.6, 5.9, 8.5, 0.3);              # v26 : panneau à messages variables (lettres orange) un portique sur deux
        for my $h (6.35, 7.0, 7.65) { my $l = 1.6 + rand 2.6; boite('orange', $s - 0.47, -2.3 - $l, -2.3, $h, $h + 0.34, 0.04) } } else { panneaux($s - 0.3, -1, 5.9, 8.5, 2, 8.4) } }
# ===== ponts au-dessus : tablier, garde-corps, piles jusqu'au sol
for my $s (@Zones::PONTS) { boite('beton', $s, -62, 62, 6.5, 7.7, 11, plat => 1); boite('beton', $s + $_, -62, 62, 7.7, 8.6, 0.3, plat => 1) for -5.3, 5.3;
    for my $r (-58, -40, -22, 22, 40, 58) { my $w = W($s, $r, 0, 1); my $g = sol(@$w[0, 1]) - $w->[2] - 2; boite('beton', $s + $_, $r - 0.7, $r + 0.7, $g, 6.5, 1.4, plat => 1, faces => 'gdar') for -3, 3 }
    for (my $r = -55; $r <= 55; $r += 22) { boite('metal', $s + 5, $r - 0.06, $r + 0.06, 8.6, 13, 0.12, plat => 1, faces => 'gdar'); boite('orange', $s + 4.2, $r - 0.25, $r + 0.25, 12.9, 13.05, 1.4, plat => 1) } }
# ===== arches lumineuses
for (['bleu', '0.15;0.3;1;1', @Zones::ARCHES_BLEUES], ['neon', '0.85;0.92;1;1', @Zones::ARCHES_BLANCHES]) { my ($m, $col, @s) = @$_;
    for my $s (@s) { arc($m, $s, 0, 0, 15.6, 9.6, 0.22, 0.5, 30); arc('metal', $s, 0, -0.9, 15.85, 10.7, 0.3, 0.9, 30); lumiere($s, $_, 7.8, $col, 34, 26) for -7.5, 7.5 } }
# ===== villes : tours posées sur le relief, fenêtres éclairées, balise rouge au sommet
my @EMPRISES;                                               # v25 : [x, y, rayon] monde de ce qui est posé dans la campagne (les haies l'évitent)
{ my @pose; my $nf = 0;
  for my $v (@Zones::VILLES) { my ($a, $b, $n) = @$v; my $k = 0;
    for (1 .. 6000) { last if $k >= $n; my $s = $a + rand($b - $a); my $q = rand() < 0.5 ? -1 : 1; my $r = $q * (58 + 150 * rand()**1.4); my ($w, $l) = (14 + rand 12, 14 + rand 14);
        next if grep { abs($s - $_) < 45 } @Zones::PONTS_DECOR, @Zones::PONTS; next if $r > 0 && $s > 7450 && $s < 8550;
        next if $r < 0 && $s > 3500 && $s < 4450; my $c = W($s, $r, 0, 1); next if grep { ($_->[0] - $c->[0])**2 + ($_->[1] - $c->[1])**2 < 36**2 } @pose;
        my $d = 9e9; for (my $i = 0; $i < $#T; $i += 10) { my $e = ($T[$i][0] - $c->[0])**2 + ($T[$i][1] - $c->[1])**2; $d = $e if $e < $d } next if $d < 50**2;
        my $g = sol(@$c[0, 1]) - $c->[2]; next if $g < -110; my $H = 14 + 62 * rand()**1.8; push @pose, $c; $k++; push @EMPRISES, [@$c[0, 1], sqrt($w * $w + $l * $l) / 2 + 4];                   # H : hauteur au-dessus de la route
        boite('beton', $s, $r - $w / 2, $r + $w / 2, $g - 5, $H, $l, plat => 1, faces => 'gdarh'); boite('beton', $s, $r - $w / 4, $r + $w / 4, $H, $H + 3, $l / 3, plat => 1, faces => 'gdarh');
        boite('rouge', $s, $r - 0.3, $r + 0.3, $H + 3, $H + 3.6, 0.6, plat => 1) if $H > 42;
        my ($R, $F) = dirs($s); my $lit = 0.22 + rand 0.2; my $mat = rand() < 0.25 ? 'panblanc' : 'fenetre'; my $bas = $g + 4 > -24 ? $g + 4 : -24;
        for my $fa ([-$q, 'r', $l], [-1, 'f', $w], [1, 'f', $w]) { my ($sg, $ax, $lg) = @$fa; my ($N, $U, $dn, $co) = $ax eq 'r' ? ($R, $F, $w / 2, 1) : ($F, $R, $l / 2, 1);
            for (my $h = $bas; $h < $H - 2; $h += 3.4) { for (my $u = -$lg / 2 + 1.6; $u < $lg / 2 - 1; $u += 2.9) { next if rand() > $lit; $nf++;
                my $P = sub { my ($du, $dh) = @_; [(map { $c->[$_] + $N->[$_] * $sg * ($dn + 0.06) + $U->[$_] * ($u + $du) } 0, 1), $c->[2] + $h + $dh] };
                quad($mat, $s, [$P->(-0.75, 0), $P->(0.75, 0), $P->(0.75, 1.5), $P->(-0.75, 1.5)], [map { $sg * $_ } @$N]) } } } }
    print "ville $a-$b : $k immeubles\n" } print "fenetres : $nf\n" }
# ===== campagne (v25) : hameaux et fermes aux fenêtres éclairées, éoliennes à feu rouge (plan dans Zones.pm)
sub hz { [cos $_[0], sin $_[0], 0] }                                      # horizontale d'angle a (rad)
sub pt { my ($c, $A, $B, $u, $v, $z) = @_; [$c->[0] + $A->[0] * $u + $B->[0] * $v, $c->[1] + $A->[1] * $u + $B->[1] * $v, $z] }
sub face { my ($m, $s, $p, $uv, $d) = @_; my $n = unit(cross(sub3($p->[2], $p->[0]), sub3($p->[3], $p->[1]))); $n = [map { -$_ } @$n] if dot($n, $d) < 0; quad($m, $s, $p, $n, $uv) }   # face tournée vers d
sub libre { my ($p, $m) = @_; for (@EMPRISES) { return 0 if ($_->[0] - $p->[0])**2 + ($_->[1] - $p->[1])**2 < ($_->[2] + $m)**2 } 1 }
sub prisme { my ($m, $s, $c, $ang, $a, $b, $z0, $z1) = @_; my ($A, $B) = (hz($ang), hz($ang + $PI / 2));      # boîte d'axe A (demi-longueurs a, b)
    for my $sg (-1, 1) { face($m, $s, [pt($c, $A, $B, $sg * $a, -$b, $z0), pt($c, $A, $B, $sg * $a, $b, $z0), pt($c, $A, $B, $sg * $a, $b, $z1), pt($c, $A, $B, $sg * $a, -$b, $z1)], [[0, $z0], [2 * $b, $z0], [2 * $b, $z1], [0, $z1]], [map { $sg * $_ } @$A]);
        face($m, $s, [pt($c, $A, $B, -$a, $sg * $b, $z0), pt($c, $A, $B, $a, $sg * $b, $z0), pt($c, $A, $B, $a, $sg * $b, $z1), pt($c, $A, $B, -$a, $sg * $b, $z1)], [[0, $z0], [2 * $a, $z0], [2 * $a, $z1], [0, $z1]], [map { $sg * $_ } @$B]) }
    face($m, $s, [pt($c, $A, $B, -$a, -$b, $z1), pt($c, $A, $B, $a, -$b, $z1), pt($c, $A, $B, $a, $b, $z1), pt($c, $A, $B, -$a, $b, $z1)], [[0, 0], [2 * $a, 0], [2 * $a, 2 * $b], [0, 2 * $b]], [0, 0, 1]) }
# maison à deux pans : faîtage selon l'angle ang (longueur l), largeur w, murs de H m ; fenêtres allumées avec la probabilité lit
sub maison { my ($s, $c, $ang, $w, $l, $H, $mur, $lit) = @_; my ($A, $B) = (hz($ang), hz($ang + $PI / 2)); my $g = sol(@$c[0, 1]); my ($z0, $z1, $z2) = ($g - 3, $g + $H, $g + $H + 0.38 * $w); my $P = sub { pt($c, $A, $B, @_) }; my $nf = 0;
    for my $sg (-1, 1) { my ($u, $v) = ($sg * $l / 2, $sg * $w / 2); my ($dA, $dB) = ([map { $sg * $_ } @$A], [map { $sg * $_ } @$B]);
        face($mur, $s, [$P->(-$l / 2, $v, $z0), $P->($l / 2, $v, $z0), $P->($l / 2, $v, $z1), $P->(-$l / 2, $v, $z1)], [[0, $z0], [$l, $z0], [$l, $z1], [0, $z1]], $dB);
        face($mur, $s, [$P->($u, -$w / 2, $z0), $P->($u, $w / 2, $z0), $P->($u, $w / 2, $z1), $P->($u, -$w / 2, $z1)], [[0, $z0], [$w, $z0], [$w, $z1], [0, $z1]], $dA);
        face($mur, $s, [$P->($u, -$w / 2, $z1), $P->($u, $w / 2, $z1), $P->($u, 0, $z2), $P->($u, 0, $z2)], [[0, 0], [$w, 0], [$w / 2, $z2 - $z1], [$w / 2, $z2 - $z1]], $dA);   # pignon
        my $rw = sqrt(($w / 2 + 0.5)**2 + ($z2 - $z1 + 0.3)**2);
        face('metal', $s, [$P->(-$l / 2 - 0.4, $sg * ($w / 2 + 0.5), $z1 - 0.3), $P->($l / 2 + 0.4, $sg * ($w / 2 + 0.5), $z1 - 0.3), $P->($l / 2 + 0.4, 0, $z2 + 0.05), $P->(-$l / 2 - 0.4, 0, $z2 + 0.05)], [[0, 0], [$l + 0.8, 0], [$l + 0.8, $rw], [0, $rw]], [@$dB[0, 1], 1]);
        next unless $lit; for my $h ($H > 5.6 ? (1.0, 3.7) : 1.0) { for (my $x = -$l / 2 + 1.8; $x < $l / 2 - 1.2; $x += 2.8) { next if rand() > $lit; $nf++; my $y = $sg * ($w / 2 + 0.06);
            face('fenetre', $s, [$P->($x - 0.55, $y, $g + $h), $P->($x + 0.55, $y, $g + $h), $P->($x + 0.55, $y, $g + $h + 1.2), $P->($x - 0.55, $y, $g + $h + 1.2)], undef, $dB) } } }
    push @EMPRISES, [@$c[0, 1], sqrt($l * $l + $w * $w) / 2 + 3]; $nf }
# poutre de section carrée w entre deux points du monde (pylônes, câbles, poteaux)
sub barre { my ($m, $s, $a, $b, $w) = @_; my $D = unit(sub3($b, $a)); my $U = abs($D->[2]) > 0.95 ? [1, 0, 0] : unit(cross($D, [0, 0, 1])); my $V = cross($U, $D); my $h = $w / 2; my $L = sqrt dot(sub3($b, $a), sub3($b, $a));
    my $ng = sub { [map { -$_ } @{ $_[0] }] };
    for my $f ([$U, $V], [$V, $ng->($U)], [$ng->($U), $ng->($V)], [$ng->($V), $U]) { my ($n, $t) = @$f; my $o = sub { my ($p, $k) = @_; [map { $p->[$_] + $n->[$_] * $h + $t->[$_] * $k * $h } 0 .. 2] };
        face($m, $s, [$o->($a, -1), $o->($b, -1), $o->($b, 1), $o->($a, 1)], [[0, 0], [$L, 0], [$L, $w], [0, $w]], $n) } }
sub lumw { my ($p, $col, $int, $rad) = @_; push @LUM, sprintf '%.2f %.2f %.2f %s %g %g', @$p[0 .. 2], $col, $int, $rad }    # lumière en coordonnées du monde
sub tour { my ($m, $s, $c, $R, $z0, $z1) = @_; for my $j (0 .. 7) { my ($a, $b) = map { $_ * $PI / 4 } $j, $j + 1; my $P = sub { [$c->[0] + $R * cos $_[0], $c->[1] + $R * sin $_[0], $_[1]] };   # tour octogonale crénelée
        face($m, $s, [$P->($a, $z0), $P->($b, $z0), $P->($b, $z1), $P->($a, $z1)], [[0, $z0], [$R * 0.77, $z0], [$R * 0.77, $z1], [0, $z1]], hz(($a + $b) / 2));
        face($m, $s, [$P->($a, $z1), $P->($b, $z1), [@$c[0, 1], $z1], [@$c[0, 1], $z1]], [[0, 0], [$R * 0.77, 0], [$R * 0.4, $R], [$R * 0.4, $R]], [0, 0, 1]);
        my $mc = hz(($a + $b) / 2); prisme($m, $s, [$c->[0] + $mc->[0] * ($R - 0.5), $c->[1] + $mc->[1] * ($R - 0.5)], ($a + $b) / 2 + $PI / 2, 0.8, 0.5, $z1, $z1 + 1.3) } }

# ===== v26 : lac au fond des vallées (plan d'eau à 4 m au-dessus du point le plus bas du relief)
my @LAC;
for my $v (@Zones::VALLEES) { my ($c, $w) = @$v; my $zm = 9e9;
    for (my $s = $c - $w; $s <= $c + $w; $s += 10) { for (my $r = -200; $r <= 200; $r += 10) { my $p = W($s, $r, 0, 1); my $z = Terre::jeu(@$p[0, 1]); $zm = $z if $z < $zm } }
    my $zl = $zm + 4; push @LAC, [$c - $w - 40, $c + $w + 40, $zl]; my $n = 0;
    for (my $s = $c - $w - 40; $s < $c + $w + 40; $s += 10) { for (my $r = -340; $r < 340; $r += 10) { my @p = map { W(@$_, 0, 1) } [$s, $r], [$s + 10, $r], [$s + 10, $r + 10], [$s, $r + 10];
        next unless grep { Terre::jeu(@$_[0, 1]) < $zl } @p; quad('eau', $s + 5, [map { [@$_[0, 1], $zl] } @p], [0, 0, 1], [[$s, $r], [$s + 10, $r], [$s + 10, $r + 10], [$s, $r + 10]]); $n++ } }
    printf "lac : %.0f m d'altitude (%.0f m sous la route), %d carres de 10 m\n", $zl, (at($c))[2] - $zl, $n }
sub au_lac { my ($s, $p) = @_; for (@LAC) { return 1 if $s > $_->[0] - 60 && $s < $_->[1] + 60 && Terre::jeu(@$p[0, 1]) < $_->[2] + 1.5 } 0 }

# ===== v26 : routes secondaires : sur le pont, descente de la rampe, champs, hameau au bout ; lampadaires au sodium
my @HAMR;
for my $rt (@Zones::ROUTES) { my ($b, $q) = @$rt; my (@L, @R);
    for (my $d = 62; $d <= 238; $d += 4) { my ($l, $r) = map { Terre::point($b + $_, $q * $d) } -3.5, 3.5; $_->[2] += 0.06 for $l, $r; push @L, $l; push @R, $r; push @EMPRISES, [($l->[0] + $r->[0]) / 2, ($l->[1] + $r->[1]) / 2, 5] }
    for my $i (0 .. $#L - 1) { my $d = 62 + 4 * $i; face('bitume', $b, [$L[$i], $L[$i + 1], $R[$i + 1], $R[$i]], [[$d, 0], [$d + 4, 0], [$d + 4, 7], [$d, 7]], [0, 0, 1]) }
    for (my $d = 85; $d <= 230; $d += 36) { my $g = Terre::point($b - 5.3, $q * $d); my $t = Terre::point($b - 2.2, $q * $d); my $z = $g->[2] + 8.4;
        barre('metal', $b, [@$g[0, 1], $g->[2] - 0.5], [@$g[0, 1], $z], 0.2); barre('metal', $b, [@$g[0, 1], $z], [@$t[0, 1], $z], 0.1); barre('orange', $b, [@$t[0, 1], $z - 0.2], [@$t[0, 1], $z - 0.05], 0.5);
        lumw([@$t[0, 1], $z - 0.6], '1;0.62;0.28;1', 25, 30) }
    push @HAMR, [$b, $q, 262, 4] }
printf "routes secondaires : %d\n", scalar @Zones::ROUTES;

# ===== v26 : station-service du sens inverse (à droite) : dalle, auvent éclairé, pompes, boutique
{ my ($a, $b) = @Zones::STATION; my $cs = $a + 160; my $sh = $a + 260;
  for (my $s = $a; $s < $b; $s += 20) { for my $z ([15.2, 30], [30, 45], [45, 58]) { my ($r0, $r1) = @$z; quad('bitume', $s + 10, [W($s, $r0, -0.04), W($s + 20, $r0, -0.04), W($s + 20, $r1, -0.04), W($s, $r1, -0.04)], [0, 0, 1], [[$s, $r0], [$s + 20, $r0], [$s + 20, $r1], [$s, $r1]]) }
      boite('beton', $s + 10, 57.8, 58.4, -1.5, 0.5, 20); push @EMPRISES, [@{ W($s + 10, 36, 0) }[0, 1], 24] }
  for my $s ($cs - 10, $cs + 10) { boite('metal', $s, $_ - 0.25, $_ + 0.25, -0.04, 5.2, 0.5, faces => 'gdar') for 27, 37 }
  boite('metal', $cs, 24, 40, 5.2, 6.0, 28); boite('neon', $cs, $_ - 0.15, $_ + 0.15, 5.1, 5.2, 26) for 26.5, 30, 34, 37.5;
  for my $s ($cs - 6, $cs + 6) { boite('panbleu', $s, $_ - 0.4, $_ + 0.4, -0.04, 1.8, 1, faces => 'gdarh') for 29.5, 34.5 }
  lumiere($_, 32, 4.8, '0.85;0.92;1;1', 30, 26) for $cs - 8, $cs + 8;
  boite('beton', $sh, 40, 52, -0.04, 4.5, 20); boite('metal', $sh, 39.5, 52.5, 4.5, 4.9, 21); boite('fenetre', $sh, 39.9, 40, 0.5, 2.8, 15, faces => 'g'); lumiere($sh, 36, 4, '1;0.85;0.6;1', 20, 22) }

# ===== v26 : château éclairé sur le talus : courtines crénelées, quatre tours, donjon aux fenêtres allumées
{ my ($s, $q, $r) = @Zones::CHATEAU; my $c = W($s, $q * $r, 0, 1); my $g = sol(@$c[0, 1]); my $ang = (at($s))[3] + 0.35; my ($A, $B) = (hz($ang), hz($ang + $PI / 2)); my $P = sub { pt($c, $A, $B, @_) };
  my ($a, $b, $hm, $z0) = (28, 20, 11, $g - 8); my @co = ([-$a, -$b], [$a, -$b], [$a, $b], [-$a, $b]);
  for my $k (0 .. 3) { my ($p, $o) = ($P->(@{ $co[$k] }, 0), $P->(@{ $co[($k + 1) % 4] }, 0)); my $L = sqrt(($o->[0] - $p->[0])**2 + ($o->[1] - $p->[1])**2); my $wa = atan2($o->[1] - $p->[1], $o->[0] - $p->[0]); my $D = hz($wa);
      my $m = [($p->[0] + $o->[0]) / 2, ($p->[1] + $o->[1]) / 2]; prisme('roche', $s, $m, $wa, $L / 2, 1.2, $z0, $g + $hm);
      for (my $x = -$L / 2 + 6; $x < $L / 2 - 5; $x += 2.6) { prisme('roche', $s, [$m->[0] + $D->[0] * $x, $m->[1] + $D->[1] * $x], $wa, 0.65, 1.2, $g + $hm, $g + $hm + 1.3) }
      my $tc = $P->(@{ $co[$k] }, 0); tour('roche', $s, $tc, 5, $z0, $g + 17); my $e = unit([$tc->[0] - $c->[0], $tc->[1] - $c->[1], 0]);
      lumw([$tc->[0] + $e->[0] * 9, $tc->[1] + $e->[1] * 9, $g + 3], '1;0.78;0.5;1', 40, 35) }
  prisme('roche', $s, $c, $ang, 7, 7, $z0, $g + 25); for my $x (-6.2, -3.1, 0, 3.1, 6.2) { for my $y (-6.2, 6.2) { prisme('roche', $s, $P->($x, $y, 0), $ang, 0.6, 0.6, $g + 25, $g + 26.3); prisme('roche', $s, $P->($y, $x, 0), $ang, 0.6, 0.6, $g + 25, $g + 26.3) } }
  for my $h (8, 14, 19.5) { for my $f ([$A, $B], [$B, [map { -$_ } @$A]], [[map { -$_ } @$A], [map { -$_ } @$B]], [[map { -$_ } @$B], $A]) { my ($n, $t) = @$f; next if rand() < 0.35;
      my $Q = sub { my ($u, $z) = @_; [$c->[0] + $n->[0] * 7.06 + $t->[0] * $u, $c->[1] + $n->[1] * 7.06 + $t->[1] * $u, $g + $z] }; face('fenetre', $s, [$Q->(-0.35, $h), $Q->(0.35, $h), $Q->(0.35, $h + 1.7), $Q->(-0.35, $h + 1.7)], undef, $n) } }
  lumw([@$c[0, 1], $g + 30], '1;0.78;0.5;1', 35, 40); push @EMPRISES, [@$c[0, 1], 45]; print "chateau en s = $s\n" }

my ($NM, $NFC, $NE) = (0, 0, 0);
for my $h (@Zones::HAMEAUX, @HAMR) { my ($s0, $q, $r0, $n) = @$h; my $k = 0;
    for (1 .. 300) { last if $k >= $n; my $s = $s0 + (rand() - 0.5) * 140; my $r = $q * ($r0 + (rand() - 0.5) * 100); my $c = W($s, $r, 0, 1); next unless libre($c, 12) && !au_lac($s, $c);
        my $ang = (at($s))[3] + (rand() - 0.5) * 0.5 + (rand() < 0.5 ? $PI / 2 : 0); my $H = rand() < 0.4 ? 6 : 5 + rand 0.5;
        $NFC += maison($s, $c, $ang, 7 + rand 3, 9 + rand 5, $H, rand() < 0.6 ? 'brique' : 'beton', 0.45); $k++; $NM++ }
    my $c = W($s0, $q * $r0, 0, 1); lumiere($s0, $q * $r0, sol(@$c[0, 1]) - $c->[2] + 7, '1;0.72;0.42;1', 30, 45) }      # éclairage de la rue
for (my ($k, $t) = (0, 0); $k < $Zones::FERMES && $t < 2000; $t++) {      # fermes : maison et hangar
    my $s = $Zones::HAIES_DE + rand($Zones::FIN - $Zones::HAIES_DE); my $q = rand() < 0.5 ? -1 : 1; my $r = $q * (240 + rand 330); my $c = W($s, $r, 0, 1); next unless libre($c, 55) && !au_lac($s, $c);
    my $ang = (at($s))[3] + (rand() - 0.5) * 0.6; my $A = hz($ang); $NFC += maison($s, $c, $ang, 7.5, 11, 5.2, 'brique', 0.5);
    my $o = rand() < 0.5 ? -24 : 24; maison($s, [$c->[0] + $A->[0] * $o, $c->[1] + $A->[1] * $o, 0], $ang + $PI / 2, 13, 22, 6.5, 'metal', 0);
    lumiere($s, $r, sol(@$c[0, 1]) - $c->[2] + 5, '1;0.8;0.55;1', 18, 28) if rand() < 0.6; $k++; $NM += 2 }
for my $e (@Zones::EOLIENNES) { my ($s0, $q, $r0, $n, $pas) = @$e;          # mât de 80 m, nacelle, trois pales de 38 m, feu rouge
    for my $k (0 .. $n - 1) { my $s = $s0 + $k * $pas; my $r = $q * ($r0 + (rand() - 0.5) * 30); my $c = W($s, $r, 0, 1);
        for (1 .. 10) { last if libre($c, 40); $r += $q * 20; $c = W($s, $r, 0, 1) }                      # pales loin des tours et des maisons
        my $g = sol(@$c[0, 1]); my ($zb, $zt) = ($g - 2, $g + 78);
        for my $j (0 .. 7) { my ($a, $b) = map { $_ * $PI / 4 } $j, $j + 1; my $P = sub { my ($t, $rr, $z) = @_; [$c->[0] + $rr * cos $t, $c->[1] + $rr * sin $t, $z] };
            face('beton', $s, [$P->($a, 2.3, $zb), $P->($b, 2.3, $zb), $P->($b, 1.4, $zt), $P->($a, 1.4, $zt)], [[1.6 * $j, $zb], [1.6 * ($j + 1), $zb], [1.6 * ($j + 1), $zt], [1.6 * $j, $zt]], hz(($a + $b) / 2)) }
        my $Y = 200 * $PI / 180; my ($A, $B) = (hz($Y), hz($Y + $PI / 2)); prisme('beton', $s, [$c->[0] - $A->[0] * 1.5, $c->[1] - $A->[1] * 1.5], $Y, 5, 1.6, $zt - 0.4, $zt + 3);
        my $hub = [$c->[0] + $A->[0] * 4.2, $c->[1] + $A->[1] * 4.2, $zt + 1.3]; prisme('beton', $s, $hub, $Y, 1.2, 1, $zt + 0.3, $zt + 2.3); prisme('rouge', $s, [$c->[0] - $A->[0] * 5, $c->[1] - $A->[1] * 5], $Y, 0.3, 0.3, $zt + 3, $zt + 3.5);
        my $t0 = rand 2 * $PI;
        for my $p (0 .. 2) { my $t = $t0 + $p * 2 * $PI / 3; my ($ct, $st) = (cos $t, sin $t); my $D = [$B->[0] * $ct, $B->[1] * $ct, $st]; my $E = [-$B->[0] * $st, -$B->[1] * $st, $ct];
            for my $sg (-1, 1) { my $f = sub { my ($l, $w) = @_; [map { $hub->[$_] + $A->[$_] * ($sg * 0.05 + 1.3) + $D->[$_] * $l + $E->[$_] * $w } 0 .. 2] };
                face('beton', $s, [$f->(1.2, -0.8), $f->(38, -0.15), $f->(38, 0.15), $f->(1.2, 0.8)], [[0, 0], [37, 0], [37, 0.3], [0, 1.6]], [map { $sg * $_ } @$A]) } }
        push @EMPRISES, [@$c[0, 1], 10]; $NE++ } }
printf "campagne : %d maisons et hangars (%d fenetres allumees), %d eoliennes\n", $NM, $NFC, $NE;

# ===== v26 : ligne à haute tension : pylônes en treillis de 42 m (feu rouge au sommet), six câbles qui pendent entre eux
{ my @W = @Zones::LIGNE_HT; my (@pl, @P, $nb);
  for my $i (0 .. $#W) { push @pl, $W[$i]; last if $i == $#W; my ($a, $b) = @W[$i, $i + 1]; my $L = sqrt(($b->[0] - $a->[0])**2 + ($b->[1] - $a->[1])**2); my $n = int($L / 300 + 0.5) || 1;
      for my $k (1 .. $n - 1) { my @p = map { $a->[$_] + $k / $n * ($b->[$_] - $a->[$_]) } 0, 1; push @pl, \@p if abs($p[1]) > 60 } }         # jamais sur l'autoroute
  for my $p (@pl) { my ($s, $r) = @$p; my $c = W($s, $r, 0, 1); for (1 .. 8) { last if libre($c, 12) && !au_lac($s, $c); $r += ($r < 0 ? -15 : 15); $c = W($s, $r, 0, 1) } push @P, [$s, $c, sol(@$c[0, 1])]; push @EMPRISES, [@$c[0, 1], 9] }
  for my $i (0 .. $#P) { my ($s, $c, $g) = @{ $P[$i] }; my ($pa, $pb) = ($P[$i ? $i - 1 : 0][1], $P[$i < $#P ? $i + 1 : $#P][1]); my $ang = atan2($pb->[1] - $pa->[1], $pb->[0] - $pa->[0]);
      my ($A, $B) = (hz($ang), hz($ang + $PI / 2)); my $K = sub { my ($i, $j, $z) = @_; my $h = 4 - 3 * ($z - $g) / 42; pt($c, $A, $B, $i * $h, $j * $h, $z) };
      my @cr = ([-1, -1], [1, -1], [1, 1], [-1, 1]); my @lv = map { $g + $_ } 0, 8, 16, 24, 32, 42;
      barre('metal', $s, $K->(@$_, $g - 1), $K->(@$_, $g + 42), 0.4) for @cr;
      for my $l (0 .. $#lv - 1) { for my $f (0 .. 3) { my ($u, $v) = @cr[$f, ($f + 1) % 4]; barre('metal', $s, $K->(@$u, $lv[$l]), $K->(@$v, $lv[$l + 1]), 0.15); barre('metal', $s, $K->(@$v, $lv[$l]), $K->(@$u, $lv[$l + 1]), 0.15);
          barre('metal', $s, $K->(@$u, $lv[$l + 1]), $K->(@$v, $lv[$l + 1]), 0.2) } }
      for my $a ([30, 9], [37, 6.8]) { my ($z, $L) = @$a; barre('metal', $s, pt($c, $A, $B, 0, -$L, $g + $z), pt($c, $A, $B, 0, $L, $g + $z), 0.5) }
      barre('metal', $s, pt($c, $A, $B, 0, 0, $g + 42), pt($c, $A, $B, 0, 0, $g + 46), 0.3); barre('rouge', $s, pt($c, $A, $B, 0, 0, $g + 46), pt($c, $A, $B, 0, 0, $g + 46.5), 0.5);
      my @at = map { my ($z, $y) = @$_; barre('beton', $s, pt($c, $A, $B, 0, $y, $g + $z), pt($c, $A, $B, 0, $y, $g + $z - 2.2), 0.25); pt($c, $A, $B, 0, $y, $g + $z - 2.2) } [30, -8.5], [30, -4.6], [37, -6.2], [30, 8.5], [30, 4.6], [37, 6.2];
      push @{ $P[$i] }, \@at }
  for my $i (0 .. $#P - 1) { my $s = ($P[$i][0] + $P[$i + 1][0]) / 2;
      for my $k (0 .. 5) { my ($a, $b) = ($P[$i][3][$k], $P[$i + 1][3][$k]); my $L = sqrt dot(sub3($b, $a), sub3($b, $a)); my $sag = $L * $L / 12000;
          my $C = sub { my $t = shift; [map({ $a->[$_] + $t * ($b->[$_] - $a->[$_]) } 0, 1), $a->[2] + $t * ($b->[2] - $a->[2]) - 4 * $sag * $t * (1 - $t)] };
          barre('metal', $s, $C->($_ / 10), $C->(($_ + 1) / 10), 0.07) for 0 .. 9 } }
  printf "ligne haute tension : %d pylones\n", scalar @P }

# ===== v26 : chantier de nuit sur l'accotement du sens inverse : cônes le long de la voie lente, camion à flèche lumineuse, tour d'éclairage
{ my ($a, $b) = @Zones::CHANTIER; my $m = ($a + $b) / 2; my $ang = (at($m))[3]; my ($A, $B) = (hz($ang), hz($ang + $PI / 2)); my $n = 0;
  for (my $s = $a; $s <= $b; $s += 8) { my $c = W($s, 11.95, 0); prisme('orange', $s, $c, (at($s))[3], 0.18, 0.18, $c->[2] - 0.02, $c->[2] + 0.75); $n++ }
  for (my $s = $a; $s <= $b; $s += 4) { my $c = Terre::point($s, 15.6); prisme(($n++ % 2) ? 'rouge' : 'panblanc', $s, $c, (at($s))[3], 0.05, 0.05, $c->[2] - 0.3, $c->[2] + 1) }   # balises
  my $t = Terre::point($m, 19.5); my $z = $t->[2]; prisme('metal', $m, $t, $ang, 3.4, 1.25, $z - 0.3, $z + 3); prisme('metal', $m, pt($t, $A, $B, -4.3, 0, 0), $ang, 0.9, 1.2, $z - 0.3, $z + 2.6);
  prisme('orange', $m, pt($t, $A, $B, -4.3, $_, 0), $ang, 0.25, 0.2, $z + 2.6, $z + 2.85) for -0.8, 0.8;
  my $fl = pt($t, $A, $B, 3.45, 0, 0); prisme('metal', $m, $fl, $ang, 0.08, 1.2, $z + 3, $z + 4.6);                                   # flèche, face au trafic qui arrive (sens -s)
  for my $k (0 .. 4) { my ($x, $h) = (-0.64 + 0.32 * $k, 3.85 - 0.25 * abs($k - 2)); prisme('orange', $m, pt($fl, $A, $B, 0.1, $x, 0), $ang, 0.04, 0.13, $z + $h - 0.13, $z + $h + 0.13) }   # chevron
  lumw([@$t[0, 1], $z + 4], '1;0.55;0.1;1', 30, 25);
  my $tw = Terre::point($m - 25, 21); barre('metal', $m, [@$tw[0, 1], $tw->[2] - 0.5], [@$tw[0, 1], $tw->[2] + 7], 0.2); prisme('neon', $m, [@$tw[0, 1]], $ang, 0.8, 0.3, $tw->[2] + 7, $tw->[2] + 7.6); lumw([@$tw[0, 1], $tw->[2] + 6.8], '0.9;0.95;1;1', 40, 30);
  my $mo = Terre::point($m + 30, 21); prisme('labour', $m, $mo, $ang, 3, 1.5, $mo->[2] - 0.5, $mo->[2] + 1.4);
  print "chantier : $n cones et balises\n" }

# ===== v26 : panneaux de sortie (bleus) 1 000 et 500 m avant chaque route secondaire, côté de la course
{ my %vu; my $n = 0; for my $b (grep { !$vu{$_}++ } map { $_->[0] } @Zones::ROUTES) { for my $d (1000, 500) { my $s = $b - $d; next if Zones::rive_prise($s - 5, $s + 5);
      panneaux($s, -1, 2.2, 4.6, 16.8); boite('metal', $s, $_ - 0.08, $_ + 0.08, -1.6, 2.2, 0.15, faces => 'gdar') for -17.4, -20.8; $n++ } } print "panneaux de sortie : $n\n" }
# ===== v26 : parcelles entre deux haies perpendiculaires (haies et sol) : [début, fin, longueur de la haie, haie parallèle (0 : aucune), labourée]
my %PARC; for my $q (-1, 1) { my $s = $Zones::HAIES_DE + rand 150; while ($s < $Zones::FIN) { my $s2 = $s + 180 + rand 260; my $re = 100 + rand 95; my $rp = rand() < 0.55 ? 60 + rand 120 : 0; $rp = $re if $rp > $re;
    push @{ $PARC{$q} }, [$s, $s2, $re, $rp, rand() < 0.33]; $s = $s2 } }
sub parcelle { my ($s, $q) = @_; for (@{ $PARC{$q} }) { return $_ if $s >= $_->[0] && $s < $_->[1] } undef }
# ===== sol de terre (v24, Terre.pm) : accotements, fossés, champs, talus jusqu'au relief du jeu ; rangées tous les
# 12 m, 2 m près des rampes des ponts ; rien dans la montagne du tunnel
{ my @c = @Terre::COLONNES; my @r = ((map { -$_ } reverse @c), @c); my $mi = $#c; my ($nq0, @s) = ($NQ, -300);
  my @b = (@Zones::PONTS_DECOR, @Zones::PONTS); my $f = Terre::fin() + 300;
  while ($s[-1] < $f) { my $s = $s[-1]; my $p = (grep { $s > $_ - 26 && $s < $_ + 24 } @b) ? 2 : 12; push @s, $s + $p > $f ? $f : $s + $p }
  my (@g, @N); for my $i (0 .. $#s) { $g[$i] = [map { Terre::point($s[$i], $_) } @r] }
  for my $i (0 .. $#s) { for my $k (0 .. $#r) { my ($ia, $ib, $ka, $kb) = ($i ? $i - 1 : 0, $i < $#s ? $i + 1 : $#s, $k ? $k - 1 : 0, $k < $#r ? $k + 1 : $#r);
      ($ka, $kb) = ($k, $k + 1) if $k == $mi; ($ka, $kb) = ($k - 1, $k) if $k == $mi + 1;          # pas de voisin à travers la chaussée
      my $v = unit(cross(sub3($g[$ib][$k], $g[$ia][$k]), sub3($g[$i][$kb], $g[$i][$ka]))); $v = [map { -$_ } @$v] if $v->[2] < 0; $N[$i][$k] = $v } }
  for my $i (0 .. $#s - 1) { my $sm = ($s[$i] + $s[$i + 1]) / 2; for my $k (0 .. $#r - 1) { next if $k == $mi; next if Terre::sous_tunnel($sm, (abs($r[$k]) < abs($r[$k + 1]) ? abs($r[$k]) : abs($r[$k + 1])));
      my @Q = ($g[$i][$k], $g[$i + 1][$k], $g[$i + 1][$k + 1], $g[$i][$k + 1]); my $nz = abs unit(cross(sub3($Q[2], $Q[0]), sub3($Q[3], $Q[1])))->[2]; my ($da, $db) = sort { $a <=> $b } abs($r[$k]), abs($r[$k + 1]);
      my $pc = parcelle($sm, $r[$k] < 0 ? -1 : 1); my $mat = $nz < 0.8 ? 'roche' : $pc && $pc->[4] && $da >= 32 && $db <= ($pc->[3] || $pc->[2]) && Terre::vallee($sm) < 0.1 ? 'labour' : 'herbe';   # v26 : roche si pente > 37°, champs labourés
      quad($mat, $sm, [$g[$i][$k], $g[$i + 1][$k], $g[$i + 1][$k + 1], $g[$i][$k + 1]], [$N[$i][$k], $N[$i + 1][$k], $N[$i + 1][$k + 1], $N[$i][$k + 1]],
           [[$s[$i], $r[$k]], [$s[$i + 1], $r[$k]], [$s[$i + 1], $r[$k + 1]], [$s[$i], $r[$k + 1]]]) } }
  printf "sol de terre : %d rangees, %d quadrilateres\n", scalar @s, $NQ - $nq0 }
# ===== haies bocagères (v25) : coques d'herbe de 2 m qui suivent le sol, bosses de 4 à 7 m (arbres) ; une haie
# perpendiculaire à l'autoroute tous les 180 à 440 m de chaque côté, et une fois sur deux une haie parallèle jusqu'à la suivante
if ($GJ) { $M{haie} = [@{ $M{herbe} }[0 .. 2], 2.5]; my ($nq0, $lg) = ($NQ, 0);
  my $exclu = sub { my ($s, $r) = @_; return 1 if $s < $Zones::HAIES_DE || $s > $Zones::FIN || ($s > $TA - $Zones::TALUS && $s < $TB + $Zones::TALUS);
      return 1 if $r < 0 && $s > 3400 && $s < 4450 || $r > 0 && $s > 7450 && $s < 8550; for (@Zones::PONTS_DECOR, @Zones::PONTS) { return 1 if abs($s - $_) < 26 } 0 };
  my $haie = sub { my @P = map { Terre::point(@$_) } @_; my @t = (0); push @t, $t[-1] + sqrt(($P[$_][0] - $P[$_ - 1][0])**2 + ($P[$_][1] - $P[$_ - 1][1])**2) for 1 .. $#P; my $L = $t[-1]; $lg += $L;
      my @arb = map { [rand $L, 2.5 + rand 3] } 1 .. int($L / 28) + (rand() < 0.5); my (@V, @C);
      for my $i (0 .. $#P) { my ($a, $b) = ($P[$i ? $i - 1 : 0], $P[$i < $#P ? $i + 1 : $#P]); my $T = unit([$b->[0] - $a->[0], $b->[1] - $a->[1], 0]); my $N = [-$T->[1], $T->[0], 0];
          my $bo = 0; for (@arb) { my $v = $_->[1] * exp(-(($t[$i] - $_->[0]) / 3.5)**2); $bo = $v if $v > $bo } my $h = 1.9 + 0.3 * sin($t[$i] / 5.3) + $bo; my $w = 0.9 + 0.35 * $bo;
          $V[$i] = [map { my ($x, $z) = @$_; [$P[$i][0] + $N->[0] * $x, $P[$i][1] + $N->[1] * $x, $P[$i][2] + $z] } [-$w, -0.4], [-$w * 0.95, 0.55 * $h], [-$w * 0.5, $h], [$w * 0.5, $h], [$w * 0.95, 0.55 * $h], [$w, -0.4]];
          $C[$i] = [@{ $P[$i] }[0, 1], $P[$i][2] + 0.45 * $h] }
      for my $i (0 .. $#P - 1) { for my $j (0 .. 4) { my @q = ($V[$i][$j], $V[$i + 1][$j], $V[$i + 1][$j + 1], $V[$i][$j + 1]); my $m = [map { my $k = $_; (($q[0][$k] + $q[1][$k] + $q[2][$k] + $q[3][$k]) / 4) - ($C[$i][$k] + $C[$i + 1][$k]) / 2 } 0 .. 2];
          face('haie', ($_[$i][0] + $_[$i + 1][0]) / 2, \@q, [[$t[$i], $j], [$t[$i + 1], $j], [$t[$i + 1], $j + 1], [$t[$i], $j + 1]], $m) } } };
  my $rangee = sub { my @run; for my $p (@_) { if (!$exclu->(@$p) && libre(Terre::point(@$p), 2) && !au_lac($p->[0], Terre::point(@$p))) { push @run, $p; next } $haie->(@run) if @run >= 3; @run = () } $haie->(@run) if @run >= 3 };
  for my $q (-1, 1) { for (@{ $PARC{$q} }) { my ($s, $s2, $re, $rp) = @$_;
          $rangee->(map { [$s, $q * (30 + 3 * $_)] } 0 .. int(($re - 30) / 3));
          $rangee->(map { [$s + 4 * $_, $q * $rp] } 0 .. int(($s2 - $s) / 4)) if $rp } }
  printf "haies : %.1f km, %d quadrilateres\n", $lg / 1000, $NQ - $nq0 }
# ===== v26 : bosquets (boules de feuillage) sur les talus et au pied des rampes des ponts
{ my ($nb, $nq0) = (0, $NQ);
  my $boule = sub { my ($s, $p, $R, $H) = @_; my @g; for my $i (0 .. 4) { my $la = -0.35 * $PI + $i / 4 * 0.85 * $PI; for my $j (0 .. 6) { my $lo = $j / 6 * 2 * $PI; $g[$i][$j] = [$p->[0] + $R * cos($la) * cos($lo), $p->[1] + $R * cos($la) * sin($lo), $p->[2] + $H * sin($la)] } }
      for my $i (0 .. 3) { for my $j (0 .. 5) { my @q = ($g[$i][$j], $g[$i][$j + 1], $g[$i + 1][$j + 1], $g[$i + 1][$j]); my $m = sub3([map { ($q[0][$_] + $q[1][$_] + $q[2][$_] + $q[3][$_]) / 4 } 0 .. 2], $p);
          face('haie', $s, \@q, [[$j * $R, $i * $H / 2], [($j + 1) * $R, $i * $H / 2], [($j + 1) * $R, ($i + 1) * $H / 2], [$j * $R, ($i + 1) * $H / 2]], $m) } } };
  my $groupe = sub { my ($s0, $r0, $n, $et) = @_; for (1 .. $n) { my ($s, $r) = ($s0 + (rand() - 0.5) * $et, $r0 + (rand() - 0.5) * $et); my $p = Terre::point($s, $r); my $R = 2 + rand 3;
      next if !libre($p, $R) || au_lac($s, $p) || Terre::sous_tunnel($s, abs $r); $boule->($s, [@$p[0, 1], $p->[2] + 0.5 * $R], $R, $R * (1.1 + rand 0.5)) } $nb++ };
  for (1 .. $Zones::BOSQUETS) { my $s = $Zones::HAIES_DE - 800 + rand($Zones::FIN - $Zones::HAIES_DE + 800); next if $s > $TA - $Zones::TALUS && $s < $TB + $Zones::TALUS;
      $groupe->($s, (rand() < 0.5 ? -1 : 1) * (150 + rand 380), 3 + int rand 5, 26) }
  for my $b (@Zones::PONTS_DECOR, @Zones::PONTS) { $groupe->($b + $_->[0], $_->[1], 3, 8) for [-20, -75], [20, -75], [-20, 75], [20, 75] }
  printf "bosquets : %d groupes, %d quadrilateres\n", $nb, $NQ - $nq0 }
# ===== v26 : clôture d'emprise à 27 m de l'axe (poteaux tous les 10 m, deux fils), sauf tunnel, vallées, tranchées, aire, station, chantier
{ my ($np, $nq0) = (0, $NQ);
  my $ok = sub { my ($s, $q) = @_; return 0 if $s < $Zones::CLOTURE_DE || $s > $Zones::FIN || ($s > $TA - $Zones::MUR - 10 && $s < $TB + $Zones::MUR + 10);
      return 0 if Terre::vallee($s) > 0.02 || Terre::tranchee($s) > 0.2 || ($q < 0 && $s > 3400 && $s < 4450);
      return 0 if $q > 0 && ($s > $Zones::STATION[0] - 30 && $s < $Zones::STATION[1] + 30 || $s > $Zones::CHANTIER[0] - 40 && $s < $Zones::CHANTIER[1] + 40); 1 };
  for my $q (-1, 1) { my $prev; for (my $s = $Zones::CLOTURE_DE; $s <= $Zones::FIN; $s += 10) { unless ($ok->($s, $q)) { $prev = undef; next } my $p = Terre::point($s, $q * 27);
      barre('metal', $s, [@$p[0, 1], $p->[2] - 0.3], [@$p[0, 1], $p->[2] + 1.3], 0.1); $np++;
      if ($prev) { for my $h (0.55, 1.15) { my ($a, $b) = ([@$prev[0, 1], $prev->[2] + $h], [@$p[0, 1], $p->[2] + $h]); my ($a2, $b2) = map { [@$_[0, 1], $_->[2] + 0.04] } $a, $b; my $n = cross(sub3($b, $a), [0, 0, 1]);
          face('metal', $s, [$a, $b, $b2, $a2], [[0, 0], [10, 0], [10, 0.04], [0, 0.04]], $_) for $n, [map { -$_ } @$n] } }
      $prev = $p } }
  printf "cloture : %d poteaux, %d quadrilateres\n", $np, $NQ - $nq0 }

# ===== écriture
sub f2h { my $f = shift; my $s = $f < 0 ? 0x8000 : 0; $f = abs $f; return $s if $f < 2**-14; my $e = POSIX::floor(log($f) / log 2); $e++ if 2**($e + 1) <= $f; $e-- if 2**$e > $f; my $m = int(($f / 2**$e - 1) * 1024 + 0.5); if ($m == 1024) { $m = 0; $e++ } $s | (($e + 15) << 10) | $m }
my $parse; my $D; $parse = sub { my ($p, $end) = @_; my @c; while ($p < $end) { my ($id, $sz) = unpack('a4 V', substr($D, $p, 8)); my $b = $p + 8; push @c, $id eq 'LIST' ? { id => $id, type => substr($D, $b, 4), kids => $parse->($b + 4, $b + $sz) } : { id => $id, data => substr($D, $b, $sz) }; $p = $b + $sz + ($sz & 1) } \@c };
sub ser { my $s = ''; for my $c (@{ $_[0] }) { my $b = $c->{kids} ? $c->{type} . ser($c->{kids}) : $c->{data}; $s .= $c->{id} . pack('V', length $b) . $b; $s .= "\0" if length($b) & 1 } $s }
sub liste { my ($t, $l) = @_; grep { $_->{kids} && $_->{type} eq $t } @$l }
# v25 : gabarit hors de TRACKS/COMMON/PROPS (dossier, PSI)
sub gabarit { my ($mod, $pma, $dir, $pn) = @_; my $B = $dir ? "out/WIN32/GRAPH/$dir" : $PR; $D = slurp("$B/MESH/$mod.P3D"); my $root = $parse->(12, length $D); my $psi = slurp("$B/" . ($pn // $mod) . ".PSI"); my $q = quotemeta $pma; $psi =~ m{/$q\.PMA(....)(....)}s or die "$mod : $pma introuvable\n"; my ($ig, $lod) = (unpack('V', $1), unpack('V', $2)); die "$mod : niveau $lod\n" if $lod;
    my $ch; $ch = sub { for my $n (liste('Nods', shift)) { my ($m) = liste('MeLi', $n->{kids}); return ($n, $m) if $m; my @r = $ch->($n->{kids}); return @r if @r } () }; my ($nd, $me) = $ch->($root);
    $nd->{kids} = [grep { !($_->{kids} && $_->{type} eq 'Nods') } @{ $nd->{kids} }]; my @g = liste('GeLi', $me->{kids}); my $g = $g[$ig] or die "$mod : geometrie $ig\n"; $me->{kids} = [(grep { !($_->{kids} && $_->{type} eq 'GeLi') } @{ $me->{kids} }), $g];
    my ($sg) = liste('SGLi', $g->{kids}); my %st = map { $_->{id} => $_ } @{ $sg->{kids} }; my $nv = unpack('V', substr($st{SuGe}{data}, 2, 4)); my ($mesh) = grep { $_->{id} eq 'Mesh' } @{ $me->{kids} };
    ($root, \%st, length($st{vuvs}{data}) / $nv, $st{vcol} ? substr($st{vcol}{data}, 0, 4) : '', $mesh, length($st{indx}{data}) - 6 * unpack('V', substr($st{SuGe}{data}, 6, 4))) }
open(my $ol, '>', "$TMP/formes.txt") or die; my $tot = 0;
for my $i (sort { $a <=> $b } keys %Q) { my ($OX, $OY, $OZ, $OC) = at(($i + 0.5) * $SEG); my $ra = -($OC - $PI / 2); my ($ca, $sa) = (cos $ra, sin $ra);
    for my $m (sort keys %{ $Q{$i} }) { my @q = @{ $Q{$i}{$m} }; my $part = 0;
        while (my @l = splice(@q, 0, 15000)) { my ($root, $st, $wu, $vc, $mesh, $reste) = gabarit(@{ $M{$m} }[0, 1, 5, 6]); die "$m : indices inattendus\n" if $reste; my ($vp, $vn, $vt, $vu, $ix) = ('') x 5; my @b = ((9e9) x 3, (-9e9) x 3); my $n = 0;
            for my $q (@l) { my ($P, $N, $U) = @$q; my @L = map { my ($x, $y, $z) = ($_->[0] - $OX, $_->[1] - $OY, $_->[2] - $OZ); [$x * $ca - $y * $sa, $x * $sa + $y * $ca, $z] } @$P;
                my ($e1, $e2) = (sub3($L[1], $L[0]), sub3($L[3], $L[0])); my ($a1, $b1, $a2, $b2) = ($U->[1][0] - $U->[0][0], $U->[1][1] - $U->[0][1], $U->[3][0] - $U->[0][0], $U->[3][1] - $U->[0][1]); my $sg = $a1 * $b2 - $a2 * $b1 < 0 ? -1 : 1; my $tg = [map { $sg * ($e1->[$_] * $b2 - $e2->[$_] * $b1) } 0 .. 2]; $tg = $e1 if dot($tg, $tg) < 1e-12;
                for my $k (0 .. 3) { my $v = $L[$k]; for (0 .. 2) { $b[$_] = $v->[$_] if $v->[$_] < $b[$_]; $b[3 + $_] = $v->[$_] if $v->[$_] > $b[3 + $_] } $vp .= pack('f<3', @$v); my $o = $N->[$k]; my $nl = [$o->[0] * $ca - $o->[1] * $sa, $o->[0] * $sa + $o->[1] * $ca, $o->[2]];
                    my $d = dot($tg, $nl); my $t = unit([map { $tg->[$_] - $d * $nl->[$_] } 0 .. 2]); $vn .= pack('v4', map({ f2h($_) } @$nl), 0); $vt .= pack('c4', map({ POSIX::floor($_ * 127 + 0.5) } @$t), 0);
                    my @u = map { my $x = int($_ * 4096 + ($_ < 0 ? -0.5 : 0.5)); die "UV hors limites ($m, $_)\n" if abs($x) > 32767; $x } @{ $U->[$k] }; $vu .= pack('s<*', (@u) x ($wu / 4)) }
                $ix .= pack('v6', $n, $n + 1, $n + 2, $n, $n + 2, $n + 3); $n += 4 }
            $st->{vpos}{data} = $vp; $st->{vnor}{data} = $vn; $st->{vtan}{data} = $vt; $st->{vuvs}{data} = $vu; $st->{indx}{data} = $ix; $st->{vcol}{data} = $vc x $n if $st->{vcol}; substr($st->{SuGe}{data}, 2, 8) = pack('V V', $n, 2 * @l);
            my @c = map { ($b[$_] + $b[3 + $_]) / 2 } 0 .. 2; substr($mesh->{data}, 5, 24) = pack('f<6', @b); substr($mesh->{data}, 33, 16) = pack('f<4', @c, sqrt(($b[3] - $c[0])**2 + ($b[4] - $c[1])**2 + ($b[5] - $c[2])**2)); substr($mesh->{data}, 51, 4) = pack('V', 1);
            my $fn = sprintf '%s/fm_%02d_%s%s.p3d', $TMP, $i, $m, $part++ || ''; my $body = 'PA__' . ser($root); spit($fn, 'RIFF' . pack('V', length $body) . $body); print $ol "$i|$fn|" . ($M{$m}[7] // "$DP/$M{$m}[2].PMA") . "\n"; $tot += $n } } }
close $ol; open($ol, '>', "$TMP/formes_lumieres.txt") or die; print $ol map { "$_\n" } @LUM; close $ol;
printf "formes : %d quadrilateres, %d sommets, %d lumieres\n", $NQ, $tot, scalar @LUM;
