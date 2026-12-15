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
my ($TR, $GR, $MG, $TMP) = @ARGV; die "usage: $0 TRACE RELIEF MOD/WIN32/GRAPH TMP\n" unless $TMP;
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
for my $s (@Zones::PORTIQUES) { boite('metal', $s, $_ - 0.2, $_ + 0.2, -0.8, 8.3, 0.4, faces => 'gdarh') for -15.7, 15.7; boite('metal', $s, -15.7, 15.7, $_, $_ + 0.25, 0.3) for 6.5, 8.05;
    for (my $r = -14; $r <= 14; $r += 2) { boite('metal', $s, $r - 0.05, $r + 0.05, 6.7, 8.1, 0.1, faces => 'gdar') } panneaux($s + $_ * 0.3, $_, 5.9, 8.5, 2, 8.4) for -1, 1 }
# ===== ponts au-dessus : tablier, garde-corps, piles jusqu'au sol
for my $s (@Zones::PONTS) { boite('beton', $s, -62, 62, 6.5, 7.7, 11, plat => 1); boite('beton', $s + $_, -62, 62, 7.7, 8.6, 0.3, plat => 1) for -5.3, 5.3;
    for my $r (-58, -40, -22, 22, 40, 58) { my $w = W($s, $r, 0, 1); my $g = sol(@$w[0, 1]) - $w->[2] - 2; boite('beton', $s + $_, $r - 0.7, $r + 0.7, $g, 6.5, 1.4, plat => 1, faces => 'gdar') for -3, 3 }
    for (my $r = -55; $r <= 55; $r += 22) { boite('metal', $s + 5, $r - 0.06, $r + 0.06, 8.6, 13, 0.12, plat => 1, faces => 'gdar'); boite('orange', $s + 4.2, $r - 0.25, $r + 0.25, 12.9, 13.05, 1.4, plat => 1) } }
# ===== arches lumineuses
for (['bleu', '0.15;0.3;1;1', @Zones::ARCHES_BLEUES], ['neon', '0.85;0.92;1;1', @Zones::ARCHES_BLANCHES]) { my ($m, $col, @s) = @$_;
    for my $s (@s) { arc($m, $s, 0, 0, 15.6, 9.6, 0.22, 0.5, 30); arc('metal', $s, 0, -0.9, 15.85, 10.7, 0.3, 0.9, 30); lumiere($s, $_, 7.8, $col, 34, 26) for -7.5, 7.5 } }
# ===== villes : tours posées sur le relief, fenêtres éclairées, balise rouge au sommet
{ my @pose; my $nf = 0;
  for my $v (@Zones::VILLES) { my ($a, $b, $n) = @$v; my $k = 0;
    for (1 .. 6000) { last if $k >= $n; my $s = $a + rand($b - $a); my $q = rand() < 0.5 ? -1 : 1; my $r = $q * (58 + 150 * rand()**1.4); my ($w, $l) = (14 + rand 12, 14 + rand 14);
        next if grep { abs($s - $_) < 45 } 5600, 9100, @Zones::PONTS; next if $r > 0 && $s > 7450 && $s < 8550;
        next if $r < 0 && $s > 3500 && $s < 4450; my $c = W($s, $r, 0, 1); next if grep { ($_->[0] - $c->[0])**2 + ($_->[1] - $c->[1])**2 < 36**2 } @pose;
        my $d = 9e9; for (my $i = 0; $i < $#T; $i += 10) { my $e = ($T[$i][0] - $c->[0])**2 + ($T[$i][1] - $c->[1])**2; $d = $e if $e < $d } next if $d < 50**2;
        my $g = sol(@$c[0, 1]) - $c->[2]; next if $g < -110; my $H = 14 + 62 * rand()**1.8; push @pose, $c; $k++;                    # H : hauteur au-dessus de la route
        boite('beton', $s, $r - $w / 2, $r + $w / 2, $g - 5, $H, $l, plat => 1, faces => 'gdarh'); boite('beton', $s, $r - $w / 4, $r + $w / 4, $H, $H + 3, $l / 3, plat => 1, faces => 'gdarh');
        boite('rouge', $s, $r - 0.3, $r + 0.3, $H + 3, $H + 3.6, 0.6, plat => 1) if $H > 42;
        my ($R, $F) = dirs($s); my $lit = 0.22 + rand 0.2; my $mat = rand() < 0.25 ? 'panblanc' : 'fenetre'; my $bas = $g + 4 > -24 ? $g + 4 : -24;
        for my $fa ([-$q, 'r', $l], [-1, 'f', $w], [1, 'f', $w]) { my ($sg, $ax, $lg) = @$fa; my ($N, $U, $dn, $co) = $ax eq 'r' ? ($R, $F, $w / 2, 1) : ($F, $R, $l / 2, 1);
            for (my $h = $bas; $h < $H - 2; $h += 3.4) { for (my $u = -$lg / 2 + 1.6; $u < $lg / 2 - 1; $u += 2.9) { next if rand() > $lit; $nf++;
                my $P = sub { my ($du, $dh) = @_; [(map { $c->[$_] + $N->[$_] * $sg * ($dn + 0.06) + $U->[$_] * ($u + $du) } 0, 1), $c->[2] + $h + $dh] };
                quad($mat, $s, [$P->(-0.75, 0), $P->(0.75, 0), $P->(0.75, 1.5), $P->(-0.75, 1.5)], [map { $sg * $_ } @$N]) } } } }
    print "ville $a-$b : $k immeubles\n" } print "fenetres : $nf\n" }

# ===== écriture
sub f2h { my $f = shift; my $s = $f < 0 ? 0x8000 : 0; $f = abs $f; return $s if $f < 2**-14; my $e = POSIX::floor(log($f) / log 2); $e++ if 2**($e + 1) <= $f; $e-- if 2**$e > $f; my $m = int(($f / 2**$e - 1) * 1024 + 0.5); if ($m == 1024) { $m = 0; $e++ } $s | (($e + 15) << 10) | $m }
my $parse; my $D; $parse = sub { my ($p, $end) = @_; my @c; while ($p < $end) { my ($id, $sz) = unpack('a4 V', substr($D, $p, 8)); my $b = $p + 8; push @c, $id eq 'LIST' ? { id => $id, type => substr($D, $b, 4), kids => $parse->($b + 4, $b + $sz) } : { id => $id, data => substr($D, $b, $sz) }; $p = $b + $sz + ($sz & 1) } \@c };
sub ser { my $s = ''; for my $c (@{ $_[0] }) { my $b = $c->{kids} ? $c->{type} . ser($c->{kids}) : $c->{data}; $s .= $c->{id} . pack('V', length $b) . $b; $s .= "\0" if length($b) & 1 } $s }
sub liste { my ($t, $l) = @_; grep { $_->{kids} && $_->{type} eq $t } @$l }
sub gabarit { my ($mod, $pma) = @_; $D = slurp("$PR/MESH/$mod.P3D"); my $root = $parse->(12, length $D); my $psi = slurp("$PR/$mod.PSI"); my $q = quotemeta $pma; $psi =~ m{/$q\.PMA(....)(....)}s or die "$mod : $pma introuvable\n"; my ($ig, $lod) = (unpack('V', $1), unpack('V', $2)); die "$mod : niveau $lod\n" if $lod;
    my $ch; $ch = sub { for my $n (liste('Nods', shift)) { my ($m) = liste('MeLi', $n->{kids}); return ($n, $m) if $m; my @r = $ch->($n->{kids}); return @r if @r } () }; my ($nd, $me) = $ch->($root);
    $nd->{kids} = [grep { !($_->{kids} && $_->{type} eq 'Nods') } @{ $nd->{kids} }]; my @g = liste('GeLi', $me->{kids}); my $g = $g[$ig] or die "$mod : geometrie $ig\n"; $me->{kids} = [(grep { !($_->{kids} && $_->{type} eq 'GeLi') } @{ $me->{kids} }), $g];
    my ($sg) = liste('SGLi', $g->{kids}); my %st = map { $_->{id} => $_ } @{ $sg->{kids} }; my $nv = unpack('V', substr($st{SuGe}{data}, 2, 4)); my ($mesh) = grep { $_->{id} eq 'Mesh' } @{ $me->{kids} };
    ($root, \%st, length($st{vuvs}{data}) / $nv, $st{vcol} ? substr($st{vcol}{data}, 0, 4) : '', $mesh, length($st{indx}{data}) - 6 * unpack('V', substr($st{SuGe}{data}, 6, 4))) }
open(my $ol, '>', "$TMP/formes.txt") or die; my $tot = 0;
for my $i (sort { $a <=> $b } keys %Q) { my ($OX, $OY, $OZ, $OC) = at(($i + 0.5) * $SEG); my $ra = -($OC - $PI / 2); my ($ca, $sa) = (cos $ra, sin $ra);
    for my $m (sort keys %{ $Q{$i} }) { my @q = @{ $Q{$i}{$m} }; my $part = 0;
        while (my @l = splice(@q, 0, 15000)) { my ($root, $st, $wu, $vc, $mesh, $reste) = gabarit(@{ $M{$m} }[0, 1]); die "$m : indices inattendus\n" if $reste; my ($vp, $vn, $vt, $vu, $ix) = ('') x 5; my @b = ((9e9) x 3, (-9e9) x 3); my $n = 0;
            for my $q (@l) { my ($P, $N, $U) = @$q; my @L = map { my ($x, $y, $z) = ($_->[0] - $OX, $_->[1] - $OY, $_->[2] - $OZ); [$x * $ca - $y * $sa, $x * $sa + $y * $ca, $z] } @$P;
                my ($e1, $e2) = (sub3($L[1], $L[0]), sub3($L[3], $L[0])); my ($a1, $b1, $a2, $b2) = ($U->[1][0] - $U->[0][0], $U->[1][1] - $U->[0][1], $U->[3][0] - $U->[0][0], $U->[3][1] - $U->[0][1]); my $sg = $a1 * $b2 - $a2 * $b1 < 0 ? -1 : 1; my $tg = [map { $sg * ($e1->[$_] * $b2 - $e2->[$_] * $b1) } 0 .. 2]; $tg = $e1 if dot($tg, $tg) < 1e-12;
                for my $k (0 .. 3) { my $v = $L[$k]; for (0 .. 2) { $b[$_] = $v->[$_] if $v->[$_] < $b[$_]; $b[3 + $_] = $v->[$_] if $v->[$_] > $b[3 + $_] } $vp .= pack('f<3', @$v); my $o = $N->[$k]; my $nl = [$o->[0] * $ca - $o->[1] * $sa, $o->[0] * $sa + $o->[1] * $ca, $o->[2]];
                    my $d = dot($tg, $nl); my $t = unit([map { $tg->[$_] - $d * $nl->[$_] } 0 .. 2]); $vn .= pack('v4', map({ f2h($_) } @$nl), 0); $vt .= pack('c4', map({ POSIX::floor($_ * 127 + 0.5) } @$t), 0);
                    my @u = map { my $x = int($_ * 4096 + ($_ < 0 ? -0.5 : 0.5)); die "UV hors limites ($m, $_)\n" if abs($x) > 32767; $x } @{ $U->[$k] }; $vu .= pack('s<*', (@u) x ($wu / 4)) }
                $ix .= pack('v6', $n, $n + 1, $n + 2, $n, $n + 2, $n + 3); $n += 4 }
            $st->{vpos}{data} = $vp; $st->{vnor}{data} = $vn; $st->{vtan}{data} = $vt; $st->{vuvs}{data} = $vu; $st->{indx}{data} = $ix; $st->{vcol}{data} = $vc x $n if $st->{vcol}; substr($st->{SuGe}{data}, 2, 8) = pack('V V', $n, 2 * @l);
            my @c = map { ($b[$_] + $b[3 + $_]) / 2 } 0 .. 2; substr($mesh->{data}, 5, 24) = pack('f<6', @b); substr($mesh->{data}, 33, 16) = pack('f<4', @c, sqrt(($b[3] - $c[0])**2 + ($b[4] - $c[1])**2 + ($b[5] - $c[2])**2)); substr($mesh->{data}, 51, 4) = pack('V', 1);
            my $fn = sprintf '%s/fm_%02d_%s%s.p3d', $TMP, $i, $m, $part++ || ''; my $body = 'PA__' . ser($root); spit($fn, 'RIFF' . pack('V', length $body) . $body); print $ol "$i|$fn|$DP/$M{$m}[2].PMA\n"; $tot += $n } } }
close $ol; open($ol, '>', "$TMP/formes_lumieres.txt") or die; print $ol map { "$_\n" } @LUM; close $ol;
printf "formes : %d quadrilateres, %d sommets, %d lumieres\n", $NQ, $tot, scalar @LUM;
