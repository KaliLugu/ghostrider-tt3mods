#!/usr/bin/perl
# Départ sur la bretelle d'insertion de l'aire d'autoroute (aire du mod autoroute, à gauche,
# s = 3 820 à 4 174 m, puis biseau jusqu'à 4 374 m où elle rejoint la voie lente).
# À lancer depuis la racine de tt3-decomp, après trafic_plus.pl (qui l'appelle) :
#   perl -Itools ../ghostrider-tt3mods/sources/bretelle.pl AXE.TXT AUTOROUTE/WIN32 ARCHIVE/WIN32 TMP
# Dans l'archive :
#   - TRACK_CLYPSE_1.PLM (déjà écrit par trafic_plus.pl, réécrit sur place) :
#       * sol de l'aire et du biseau (boîtes de collision, comme le sol de placer.pl) : l'aire
#         n'était qu'un décor ;
#       * glissière gauche ouverte de OUVERT_DE à OUVERT_A : boîtes Rail_G enfoncées de 50 m ;
#       * positions de départ (StartPos_01 à 08, enfants de la grille : la grille elle-même porte
#         les tronçons de route et ne bouge pas) sur l'aire, face à la bretelle ;
#       * ligne de départ, portique et caméras de départ déplacés devant les positions de départ ;
#   - IOM_SNAEFELL.PLM : tracé de course recalé (ligne de départ à la bretelle, arrivée fixe) et
#     dévié par l'aire et la bretelle ; remise en piste gardée ;
#   - AUTOROUTE_T05.P3D : glissière gauche et muret de rive enfoncés de 3 m sous le tablier dans
#     la même zone (seuls les sommets bougent : tools/p3dpatch.pl --obj).
use strict; use warnings; use TT3; use FindBin; use lib "$FindBin::Bin/route"; use Zones; use Digest::MD5 qw(md5);
my ($AXE, $SRC, $DST, $TMP) = @ARGV; die "usage: $0 AXE.TXT AUTOROUTE/WIN32 ARCHIVE/WIN32 TMP\n" unless $TMP;
mkdir $TMP;
my $TRK = 'LEVELS/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PLM';
my ($OUVERT_DE, $OUVERT_A) = (4150, 4374);            # glissière ouverte (m)
my ($AIRE_DE, $AIRE_FIN, $BISEAU_FIN) = (3825, 4174, 4374);   # aire pleine, puis biseau
my ($BORD_ROUTE, $BORD_AIRE) = (-14.5, -60.8);        # sol ajouté : du bord de la chaussée au bord de l'aire (m, à droite positif)
my $DEPART = 4010;                                    # première position de départ (m), à côté de la station-service
my @VOIES = (-18.5, -21.5);                           # positions de départ en quinconce, 8 m d'écart
my $PI = 3.14159265358979; my $deg = 180 / $PI;

sub run { system(@_) == 0 or die "echec : @_\n" }
sub plm { my ($cmd, $in, $out, @m) = @_; my $f = "$TMP/plm.args"; open(my $h, '>', $f) or die "$f: $!\n"; print $h map { "$_\n" } @m; close $h;
    system("perl tools/plm.pl $cmd '$in' '$out' '\@$f' | tail -1") == 0 or die "plm.pl $cmd a echoue\n"; unlink $f }

# --- axe (trace.txt d'autoroute, un point par mètre : x y z cap pente dévers)
my @T; open(my $tf, '<', $AXE) or die "$AXE: $!\n"; while (<$tf>) { next if /^#/; my @v = split; $T[$v[0]] = [@v[1 .. 6]] } close $tf;
sub at { my $s = shift; my $i = int($s); my $f = $s - $i; my ($a, $b) = @T[$i, $i + 1];
    (map({ $a->[$_] + $f * ($b->[$_] - $a->[$_]) } 0 .. 2), $a->[3] + $f * ((($b->[3] - $a->[3] + 540) % 360) - 180), map { $a->[$_] + $f * ($b->[$_] - $a->[$_]) } 4, 5) }
sub W { my ($s, $r, $h) = @_; my ($x, $y, $z, $c, $p, $e) = at($s); my $cr = $c / $deg; ($x + $r * sin($cr), $y - $r * cos($cr), $z + $h + $r * $e, $c, $p, $e) }
sub bord { my $s = shift; $s <= $AIRE_FIN ? $BORD_AIRE : $BORD_AIRE + ($BORD_ROUTE - 0.7 - $BORD_AIRE) * ($s - $AIRE_FIN) / ($BISEAU_FIN - $AIRE_FIN) }   # biseau : se resserre vers -15,2

my $t = TT3::read_plm("$DST/$TRK");
sub wpos { my $n = shift; my @w = (0, 0, 0); for (; $n; $n = $n->{parent} ? $t->{byid}{ $n->{parent} } : undef) { $w[$_] += $n->{t}[$_] for 0 .. 2 } @w }
my @PS = wpos($t->{byid}{ hex 'c66920d5' } // die "PitStop introuvable\n");
my (@add, @set);

# --- sol : boîtes de 3,6 m tous les 3 m, dessus au niveau de la route (comme placer.pl)
my $nb = 0;
for (my $s = $AIRE_DE; $s <= $BISEAU_FIN - 1.5; $s += 3) { my $ext = bord($s); my $l = $BORD_ROUTE - $ext; next if $l < 1;
    my $r = ($BORD_ROUTE + $ext) / 2; my ($x, $y, $z, $c, $p, $e) = W($s, $r, 0);
    my $name = sprintf 'Bretelle_Sol_%04d', $s; my $id = sprintf '%08x', unpack('N', md5("ghostrider/$name"));
    push @add, sprintf('#bbdf45a3>#c66920d5:%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, $x - $PS[0], $y - $PS[1], $z - 0.25 - $PS[2], -atan2($e, 1) * $deg, -atan2($p, 1) * $deg, $c, $id);
    push @set, "#$id:Size=3.6000;" . sprintf('%.4f', $l) . ';0.5000', "#$id:CollisionGroup=8", "#$id:Physics Material=DATA:/PHYSICALMATERIAL/CCAMCBLOCKTARMAC.PMC"; $nb++ }

# --- glissière gauche ouverte : boîtes Rail_G_<j> (pas de 12 m, centre (j + 0,5) x 12) enfoncées
my $nr = 0;
for my $n (@{ $t->{nodes} }) { next unless $n->{name} =~ /^Rail_G_(\d{4})$/; my $sc = ($1 + 0.5) * 12; next if $sc < $OUVERT_DE || $sc > $OUVERT_A + 6;
    push @set, sprintf('#%08x:pos=%.3f,%.3f,%.3f', $n->{id}, @{ $n->{t} }[0, 1], $n->{t}[2] - 50); $nr++ }
die "aucune boite Rail_G entre $OUVERT_DE et $OUVERT_A\n" unless $nr;

# --- positions de départ, dans le repère de la grille (tourné autour de z seulement)
my $g = $t->{byid}{ hex '9d628485' } or die "StartingGrid introuvable\n"; my @G = wpos($g); my $tg = $g->{t}[5] / $deg;
die "grille inclinee\n" if abs($g->{t}[3]) > 1e-3 || abs($g->{t}[4]) > 1e-3;
for my $k (1 .. 8) { my $sp = (grep { $_->{name} eq sprintf('StartPos_%02d', $k) } @{ $t->{nodes} })[0] or die "StartPos_$k introuvable\n";
    die "StartPos_$k n'est pas sous la grille\n" unless $sp->{parent} == $g->{id};
    my $s = $DEPART - 8 * ($k - 1); my ($x, $y, $z, $c) = W($s, $VOIES[($k - 1) % 2], 0.6);
    my ($dx, $dy) = ($x - $G[0], $y - $G[1]);
    push @set, sprintf('#%08x:pos=%.4f,%.4f,%.4f', $sp->{id}, $dx * cos(-$tg) - $dy * sin(-$tg), $dx * sin(-$tg) + $dy * cos(-$tg), $z - $G[2]),
               sprintf('#%08x:rot=0,0,%.4f', $sp->{id}, $c + 90 - $g->{t}[5]) }
# --- course recalée : la ligne de départ (StartingGrid_Queue, s = 1 913 m dans autoroute) passe à
# $LIGNE, juste devant les positions de départ ; la course est comprimée jusqu'à l'arrivée
# (RC2EndLaneTrigger), qui ne bouge pas ; la voie d'accès derrière la ligne est décalée d'autant.
# v9 : départ 2,1 km après la ligne et 12 m à côté du tracé -> « wrong way », téléport, écran noir
# (le jeu suit la progression depuis la ligne ; docs/edition-carte.md). Le tracé est en plus dévié
# de 12 m à gauche par l'aire et la bretelle (D, plus bas). Remise en piste gardée (placer.pl).
my $LIGNE = $DEPART + 8;
my $DEV = -12;
sub W2 { my ($s, $r, $h) = @_; my $o = 0; if ($s < 0) { $o = $s; $s = 0 } elsif ($s > $#T - 1) { $o = $s - ($#T - 1); $s = $#T - 1 }
    my ($x, $y, $z, $c, $p, $e) = at($s); my $cr = $c / $deg; $x += $o * cos($cr); $y += $o * sin($cr); $z += $o * $p;
    ($x + $r * sin($cr), $y - $r * cos($cr), $z + $h + $r * $e, $c, $p, $e) }
sub projeter { my ($x, $y, $z) = @_; my ($bs, $bd) = (0, 9e99);       # -> abscisse (prolongée hors de l'axe), à droite, hauteur
    for (my $s = 0; $s <= $#T - 1; $s += 20) { my $d = ($T[$s][0] - $x)**2 + ($T[$s][1] - $y)**2; ($bs, $bd) = ($s, $d) if $d < $bd }
    for my $s (($bs < 20 ? 0 : $bs - 20) .. ($bs + 20 > $#T - 1 ? $#T - 1 : $bs + 20)) { my $d = ($T[$s][0] - $x)**2 + ($T[$s][1] - $y)**2; ($bs, $bd) = ($s, $d) if $d < $bd }
    my $c = $T[$bs][3] / $deg; my ($dx, $dy) = ($x - $T[$bs][0], $y - $T[$bs][1]);
    my $s = $bs + $dx * cos($c) + $dy * sin($c); my $r = $dx * sin($c) - $dy * cos($c);
    my (undef, undef, $z0) = W2($s, $r, 0); ($s, $r, $z - $z0) }
# v12 : le tracé suit le milieu de la bretelle (voie de sortie de l'aire, voie d'accélération), puis rejoint
# sa ligne (6,5 m à gauche de l'axe) 100 m après la fin du biseau.
sub deviation { interp(shift, 3800, 0, 3900, $DEV, 4150, $DEV, 4220, -7.1, 4300, -7.1, 4374, -5.3, 4474, 0) }
my $q = $t->{byid}{ hex 'fc9838ee' } or die "StartingGrid_Queue introuvable\n";
my $fin = $t->{byid}{ hex '33d697b1' } or die "RC2EndLaneTrigger introuvable\n";
my ($SJ) = projeter(cadre_monde($q)); my ($SF) = projeter(cadre_monde($fin));
die sprintf("ligne de depart en s = %.0f, arrivee en s = %.0f : inattendu\n", $SJ, $SF) unless $SJ > 1000 && $SJ < $LIGNE - 500 && $SF > $LIGNE + 3000;
# v18 : l'arrivée passe de $SF à $SF2 (axe prolongé) ; ce qui est après la ligne d'arrivée est décalé d'autant
my $SF2 = $Zones::ARRIVEE; die "arrivee hors de l'axe\n" unless $SF2 < $#T - 300;
sub recaler { my $s = shift; $s < $SJ ? $s + $LIGNE - $SJ : $s <= $SF ? $LIGNE + ($s - $SJ) * ($SF2 - $LIGNE) / ($SF - $SJ) : $s + $SF2 - $SF }
# position monde -> position monde recalée et déviée ; écart de cap (deg)
sub deplacer { my ($x, $y, $z) = @_; my ($s, $r, $h) = projeter($x, $y, $z); my $s2 = recaler($s);
    my ($x2, $y2, $z2, $c2) = W2($s2, $r + deviation($s2), $h); my (undef, undef, undef, $c1) = W2($s, $r, 0); ($x2, $y2, $z2, $c2 - $c1) }
# repère d'un noeud (origine, angle autour de z) par sa chaîne de parents ; parents sans rotation en x, y
sub repere { my ($p, $n) = @_; return (0, 0, 0, 0) unless $n; my ($ox, $oy, $oz, $a) = repere($p, $n->{parent} ? $p->{byid}{ $n->{parent} } : undef);
    die "$n->{name} : parent incline\n" if abs($n->{t}[3]) > 1e-3 || abs($n->{t}[4]) > 1e-3;
    my ($x, $y) = @{ $n->{t} }[0, 1]; ($ox + $x * cos($a) - $y * sin($a), $oy + $x * sin($a) + $y * cos($a), $oz + $n->{t}[2], $a + $n->{t}[5] / $deg) }
sub cadre_monde { my $n = shift; my ($ox, $oy, $oz, $a) = repere($t, $n->{parent} ? $t->{byid}{ $n->{parent} } : undef);
    my ($x, $y) = @{ $n->{t} }[0, 1]; ($ox + $x * cos($a) - $y * sin($a), $oy + $x * sin($a) + $y * cos($a), $oz + $n->{t}[2]) }
sub vers_local { my ($p, $n, $x, $y, $z) = @_; my ($ox, $oy, $oz, $a) = repere($p, $n->{parent} ? $p->{byid}{ $n->{parent} } : undef);
    my ($dx, $dy) = ($x - $ox, $y - $oy); ($dx * cos(-$a) - $dy * sin(-$a), $dx * sin(-$a) + $dy * cos(-$a), $z - $oz) }
# éléments du départ (circuit) : file, portique, caméras de la grille, repère de distance ; puis ceux de
# l'arrivée (les quatre que placer.pl projette sur l'axe)
for my $hx (qw(fc9838ee 64ad5bf9 cab4e013 2df3ecb5 e5b67aa0 2f2fad61 33d697b1 5f19aada 4f3016d0 08b2ed4b)) { my $n = $t->{byid}{ hex $hx } or die "#$hx introuvable\n";
    my ($x, $y, $z, $dc) = deplacer(cadre_monde($n)); my @l = vers_local($t, $n, $x, $y, $z);
    push @set, sprintf('#%s:pos=%.4f,%.4f,%.4f', $hx, @l), sprintf('#%s:rot=%.4f,%.4f,%.4f', $hx, @{ $n->{t} }[3, 4], $n->{t}[5] + $dc) }
printf "course : ligne de depart %.0f -> %d m, arrivee en %.0f m (course de %.0f m au lieu de %.0f)\n", $SJ, $LIGNE, $SF2, $SF2 - $LIGNE, $SF - $SJ;

plm('add', "$DST/$TRK", "$TMP/bre.1", @add); plm('set', "$TMP/bre.1", "$DST/$TRK", @set); unlink "$TMP/bre.1";
printf "bretelle : %d boites de sol, %d boites de glissiere ouvertes (s %d a %d), depart en s = %d\n", $nb, $nr, $OUVERT_DE, $OUVERT_A, $DEPART;

# --- tronçon 5 (s 3 781 à 4 726, AUTOROUTE_T05.P3D, porté par StartingGrid01a_5 sous la grille) :
#   - glissière gauche et muret de rive enfoncés de 3 m dans l'ouverture ;
#   - ligne de bord continue de la chaussée retirée le long de la voie d'accélération (quadrilatères de
#     4 m enfoncés de 0,5 m dans le tablier) ;
#   - lampadaires de gauche qui tombaient dans la voie d'accélération reculés de 4 m (et leur lumière) ;
#   - marquage de la bretelle ajouté (copies déformées de FREEROAMING_LINE, fusionnées par
#     tools/p3dmerge.pl) : bords de la voie de sortie de l'aire, musoir hachuré, ligne d'insertion
#     discontinue (3 m de trait, 3,5 m d'espace, 30 cm), voie d'accélération puis biseau, triangle
#     hachuré entre la bretelle et le bord du biseau de l'aire.
my $car = $t->{byid}{ hex 'e19eef35' } or die "StartingGrid01a_5 introuvable\n";
my $dec = $t->{byid}{ $car->{parent} }; die "porteur du troncon 5 decale\n" if grep { abs($_) > 1e-4 } @{ $dec->{t} }[0 .. 5];
my $rc = $car->{t}[5] / $deg; my @C = @{ $car->{t} }[0 .. 2];
sub t05_monde { my ($lx, $ly, $lz) = @_; my ($x, $y) = ($lx * cos($rc) - $ly * sin($rc) + $C[0], $lx * sin($rc) + $ly * cos($rc) + $C[1]);
    ($x * cos($tg) - $y * sin($tg) + $G[0], $x * sin($tg) + $y * cos($tg) + $G[1], $lz + $C[2] + $G[2]) }
sub monde_t05 { my ($x, $y, $z) = @_; ($x, $y) = ($x - $G[0], $y - $G[1]); ($x, $y) = ($x * cos(-$tg) - $y * sin(-$tg) - $C[0], $x * sin(-$tg) + $y * cos(-$tg) - $C[1]);
    ($x * cos(-$rc) - $y * sin(-$rc), $x * sin(-$rc) + $y * cos(-$rc), $z - $C[2] - $G[2]) }
sub sr5 { my ($x, $y) = @_; my ($bs, $bd) = (0, 9e99);                 # -> abscisse, à droite (tronçon 5)
    for (my $s = 3700; $s <= 4800; $s += 10) { my $d = ($T[$s][0] - $x)**2 + ($T[$s][1] - $y)**2; ($bs, $bd) = ($s, $d) if $d < $bd }
    for my $s ($bs - 10 .. $bs + 10) { my $d = ($T[$s][0] - $x)**2 + ($T[$s][1] - $y)**2; ($bs, $bd) = ($s, $d) if $d < $bd }
    my $c = $T[$bs][3] / $deg; ($bs + ($x - $T[$bs][0]) * cos($c) + ($y - $T[$bs][1]) * sin($c), ($x - $T[$bs][0]) * sin($c) - ($y - $T[$bs][1]) * cos($c)) }
my $M = 'GRAPH/ROADS/MESH/AUTOROUTE_T05.P3D'; my $MP = 'GRAPH/ROADS/TARMAC_LARGE/AUTOROUTE_T05.PSI'; my $obj = "$TMP/t05.obj";
our @LAMPES = (4200.9, 4260.9, 4320.9); our $RECUL = -4;                # lampadaires de gauche (tous les 60 m depuis 3 780,9)
run("perl tools/p3d2obj.pl '$SRC/$M' '$obj' >/dev/null");
open(my $f, '<', $obj) or die; my @l = <$f>; close $f;
my ($part, @ligne, %nv) = (-1);
for my $i (0 .. $#l) { if ($l[$i] =~ /^o /) { $part++; next } next unless $l[$i] =~ /^v (\S+) (\S+) (\S+)(.*)$/s;
    my ($lx, $ly, $lz, $r) = ($1, $2, $3, $4); my ($s, $lat) = sr5(t05_monde($lx, $ly, $lz));
    if (($part == 8 || $part == 11) && $lat < -13 && $lat > -16 && $s >= $OUVERT_DE && $s <= $OUVERT_A) {
        $l[$i] = sprintf "v %s %s %.5f%s", $lx, $ly, $lz - 3, $r; $nv{glissiere}++ }
    elsif ($part == 2 && $lat < -11 && $lat > -12.5) { push @ligne, [$i, $s] }      # bord gauche, quadrilatères de 4 sommets
    elsif (($part == 4 || $part == 5) && (my ($sl) = grep { abs($s - $_) < 6 } @LAMPES)) {
        my ($x, $y, $z) = t05_monde($lx, $ly, $lz); my (undef, undef, undef, $c, undef, $e) = at($sl); my $cr = $c / $deg;
        $l[$i] = sprintf "v %.5f %.5f %.5f%s", monde_t05($x + $RECUL * sin($cr), $y - $RECUL * cos($cr), $z + $RECUL * $e), $r; $nv{lampadaires}++ } }
die "$M : bord gauche, sommets non groupes par 4\n" if @ligne % 4;
for (my $k = 0; $k < @ligne; $k += 4) { my $sm = 0; $sm += $ligne[$k + $_][1] / 4 for 0 .. 3; next unless $sm > 4209 && $sm < 4376;
    for my $j (0 .. 3) { $l[ $ligne[$k + $j][0] ] =~ s/^v (\S+) (\S+) (\S+)/sprintf "v %s %s %.5f", $1, $2, $3 - 0.5/e; $nv{bord}++ } }
die "$M : glissiere, bord ou lampadaires introuvables\n" unless $nv{glissiere} && $nv{bord} && $nv{lampadaires};
open($f, '>', $obj) or die; print $f @l; close $f;
run("perl tools/p3dpatch.pl '$SRC/$M' '$TMP/t05a.p3d' --obj '$obj' >/dev/null");
printf "troncon 5 : %d sommets de glissiere et muret enfonces, %d de ligne de bord, %d de lampadaires recules\n", @nv{qw(glissiere bord lampadaires)};

# marquage : quadrilatères [s0, r0, s1, r1, largeur] (r à droite positif), points (s, r) des bords
sub interp { my ($s, @p) = @_; return $p[1] if $s <= $p[0]; for (my $k = 2; $k < @p; $k += 2) { return $p[$k - 1] + ($p[$k + 1] - $p[$k - 1]) * ($s - $p[$k - 2]) / ($p[$k] - $p[$k - 2]) if $s <= $p[$k] } $p[-1] }
my @BORD_D = (3830, -15.6, 4150, -15.6, 4210, -11.85);                   # bord droit (côté autoroute) : nez du musoir
my @BORD_G = (3930, -23.5, 4120, -23.5, 4220, -15.5, 4300, -15.5, 4374, -11.85);   # bord gauche : voie d'accélération puis biseau
sub biseau_aire { my $s = shift; -15.2 + (-59.5 + 15.2) * ($BISEAU_FIN - $s) / ($BISEAU_FIN - $AIRE_FIN) }   # ligne de bord du biseau de l'aire
my @Q;
sub trait { my ($w, @p) = @_; for (my $k = 2; $k < @p; $k += 2) { my ($s0, $r0, $s1, $r1) = @p[$k - 2 .. $k + 1]; my $n = int(sqrt(($s1 - $s0)**2 + ($r1 - $r0)**2) / 4) + 1;
    push @Q, map { [$s0 + ($s1 - $s0) * $_ / $n, $r0 + ($r1 - $r0) * $_ / $n, $s0 + ($s1 - $s0) * ($_ + 1) / $n, $r0 + ($r1 - $r0) * ($_ + 1) / $n, $w] } 0 .. $n - 1 } }
trait(0.2, @BORD_D); trait(0.2, @BORD_G);
for (my $s = 4212; $s + 3 <= 4374; $s += 6.5) { trait(0.3, $s, -11.75, $s + 3, -11.75) }       # ligne d'insertion
# hachures à 45° (avançant vers l'autoroute), de 0,5 m, tous les PAS m, dans [sa, sb] x ]bas(s), haut(s)[
sub hachures { my ($sa, $sb, $pas, $bas, $haut) = @_; my $n = 0;
    for (my $c = $sa - 60; $c <= $sb; $c += $pas) { my @run;
        for (my $r = -65; $r <= -10; $r += 0.05) { my $s = $c + $r + 65; my $in = $s >= $sa && $s <= $sb && $r > $bas->($s) && $r < $haut->($s);
            if ($in) { @run = ($s, $r) unless @run; @run[2, 3] = ($s, $r) } elsif (@run) { last } }
        next unless @run == 4 && $run[2] - $run[0] > 0.5; trait(0.5, @run); $n++ } $n }
my $nh = hachures(4150, 4210, 3, sub { interp($_[0], @BORD_D) + 0.4 }, sub { -12.25 });
$nh += hachures($AIRE_FIN, $BISEAU_FIN, 5, sub { biseau_aire($_[0]) + 0.4 }, sub { interp($_[0], @BORD_G) - 0.4 });
# porteur : copies de FREEROAMING_LINE (8 quadrilatères indépendants de 4 sommets chacune), déformées
my $LINE = 'out/WIN32/GRAPH/ROADS/LINES'; my $nc = int(@Q / 8) + 1;
run(sprintf "perl tools/p3dscatter.pl '$LINE/MESH/FREEROAMING_LINE.P3D' '$TMP/marq0.p3d' --x 0 --long %.2f --pas 6.6 >/dev/null", $nc * 6.6 - 1);
run("perl tools/p3d2obj.pl '$TMP/marq0.p3d' '$TMP/marq.obj' >/dev/null");
open($f, '<', "$TMP/marq.obj") or die; @l = <$f>; close $f;
my @iv = grep { $l[$_] =~ /^v / } 0 .. $#l; die sprintf("porteur : %d sommets pour %d quadrilateres\n", scalar @iv, scalar @Q) if @iv < 4 * @Q || @iv % 4;
my @nul;
for my $k (0 .. @iv / 4 - 1) { my @v;
    if (my $q = $Q[$k]) { my ($s0, $r0, $s1, $r1, $w) = @$q; my @a = W($s0, $r0, 0.012); my @b = W($s1, $r1, 0.012);
        my ($dx, $dy) = ($b[0] - $a[0], $b[1] - $a[1]); my $d = sqrt($dx * $dx + $dy * $dy) or die "quadrilatere nul\n";
        my ($rx, $ry) = ($dy / $d * $w / 2, -$dx / $d * $w / 2);           # demi-largeur, vers la droite
        @v = map { [monde_t05(@$_)] } [$b[0] - $rx, $b[1] - $ry, $b[2]], [$a[0] - $rx, $a[1] - $ry, $a[2]], [$a[0] + $rx, $a[1] + $ry, $a[2]], [$b[0] + $rx, $b[1] + $ry, $b[2]];
        @nul = @{ $v[0] } unless @nul }
    else { @v = (\@nul) x 4 }                                            # inutilisé : triangles dégénérés
    for my $j (0 .. 3) { $l[ $iv[4 * $k + $j] ] =~ s/^v \S+ \S+ \S+/sprintf "v %.5f %.5f %.5f", @{ $v[$j] }/e } }
open($f, '>', "$TMP/marq.obj") or die; print $f @l; close $f;
run("perl tools/p3dpatch.pl '$TMP/marq0.p3d' '$TMP/marq.p3d' --obj '$TMP/marq.obj' >/dev/null");
printf "marquage de la bretelle : %d quadrilateres (%d hachures)\n", scalar @Q, $nh;

# --- v13 : jointure, glissières, décor (modèles du jeu pliés ou posés le long de l'axe comme dans
# construire.sh d'autoroute, repère du tronçon 5 : --origine au milieu du tronçon)
my $GR = 'out/WIN32/GRAPH'; my $PR = "$GR/TRACKS/COMMON/PROPS"; my $SM = 4.5 * 12288 / 13;
my $CB = "--trace '$AXE' --origine $SM";
my @AJ = ("$TMP/marq.p3d", "$LINE/FREEROAMING_LINE.PSI");
# jointure : les bords des deux tabliers (autoroute, aire) s'effacent en transparence et plongent de
# 40 cm : on voyait le vide entre eux. Bande de bitume de 3 m sous la jointure, 1 cm sous la chaussée
# (rien ne s'y superpose en surface), de l'aire à la fin du biseau.
run("perl tools/p3drepeat.pl '$GR/ROADS/MESH/TARMAC_LARGE_04.P3D' '$TMP/joint0.p3d' --rows 100 --cols 1 --sans-lod --plat --marge 0.2 >/dev/null");
run("perl tools/p3dscatter.pl '$TMP/joint0.p3d' '$TMP/joint1.p3d' --x -30.2 --long 0 --pas 1 >/dev/null");
run("perl tools/p3dcourbe.pl souple '$TMP/joint1.p3d' '$TMP/joint.p3d' $CB --s0 3822 --echelle 0.5,1 --z -0.047 >/dev/null");
push @AJ, "$TMP/joint.p3d", "$GR/ROADS/TARMAC_LARGE/TARMAC_LARGE_01_A.PSI";
# glissières (éléments de 2,48 m étirés à 12,4 m, comme le long de l'autoroute) : [nom, s0, longueur, r, biseau]
#   bord extérieur de l'aire (le tablier n'avait pas de garde-corps), bord du biseau jusqu'à la glissière
#   de l'autoroute (reprend en s = 4 374), séparation entre le parking et la voie de sortie.
my @RAILS = (['aire', $AIRE_DE, $AIRE_FIN - $AIRE_DE, -60.3], ['biseau', $AIRE_FIN, $BISEAU_FIN - $AIRE_FIN, -60.3, -14.0], ['sortie', 3930, 190, -24.0]);
my @RPTS;                                                                # polylignes (s, r) des glissières, pour les boîtes
for my $g (@RAILS) { my ($nom, $s0, $lg, $r, $anc) = @$g;
    run(sprintf "perl tools/p3dscatter.pl '$PR/MESH/GUARDRAIL02A.P3D' '$TMP/rail_$nom.0.p3d' --x %s --long %.2f --pas 12.4 --etire 5 --lod 1 >/dev/null", $r, $lg - 12.39);
    run("perl tools/p3dcourbe.pl souple '$TMP/rail_$nom.0.p3d' '$TMP/rail_$nom.p3d' $CB --s0 $s0" . (defined $anc ? " --biseau " . ($s0 + $lg) . ",$s0 --ancre $anc" : '') . " >/dev/null");
    push @AJ, "$TMP/rail_$nom.p3d", "$PR/GUARDRAIL02A.PSI";
    my $n = int(($lg - 12.39) / 12.4) + 1; my $fin = $s0 + 12.4 * $n;      # couverture réelle des éléments
    push @RPTS, [$s0, $r, $fin, defined $anc ? $anc + ($r - $anc) * ($s0 + $lg - $fin) / $lg : $r] }
# décor posé : balise « keep left » au nez du musoir, panneaux à gauche de la voie de sortie,
# lampadaires derrière la glissière de séparation (bras vers la voie), verre lumineux d'autoroute
open(my $lp, '<:raw', "$PR/LIGHTPOLE07C.PSI") or die; my $lpd = do { local $/; <$lp> }; close $lp;
$lpd =~ s/LIGHTPOLEGLASS07A\.PMA/AUTOROUTE_LAMPADR.PMA/g or die "LIGHTPOLE07C.PSI : verre introuvable\n";
open($lp, '>:raw', "$TMP/LP_LAMP.PSI") or die; print $lp $lpd; close $lp;
our @LAMPES_SORTIE = (3945, 4025, 4105); my $LAT_LAMPE = -24.6;
my @POSER = (['TRACKS/COMMON/PROPS/MESH/KEEPLEFTBLOCK01A.P3D', "$PR/KEEPLEFTBLOCK01A.PSI", '--s 4153 --lat -14.3'],
             ['PROPS/SIGNS/TRAFFIC/MESH/CASTLETOWNDOUGLASPEELA1.P3D', "$GR/PROPS/SIGNS/TRAFFIC/DIRECTION/CASTLETOWNDOUGLASPEELA1.PSI", '--s 3985 --lat -25.2'],
             ['PROPS/SIGNS/TRAFFIC/MESH/TRAFFICLANESATJUNCTION.P3D', "$GR/PROPS/SIGNS/TRAFFIC/DIRECTION/TRAFFICLANESATJUNCTION.PSI", '--s 4070 --lat -25.2'],
             ['TRACKS/COMMON/PROPS/MESH/LIGHTPOLE07C.P3D', "$TMP/LP_LAMP.PSI", '--s ' . join(',', @LAMPES_SORTIE) . " --lat $LAT_LAMPE"]);
for my $k (0 .. $#POSER) { my ($src, $psi, $o) = @{ $POSER[$k] };
    run("perl tools/p3dcourbe.pl poser '$GR/$src' '$TMP/pose$k.p3d' $CB $o >/dev/null"); push @AJ, "$TMP/pose$k.p3d", $psi }
run("perl tools/p3dmerge.pl '$TMP/t05a.p3d' '$SRC/$MP' '$DST/$M' '$DST/$MP' 'DATA:/$M' " . join(' ', map { "'$_'" } @AJ) . " >/dev/null");
printf "troncon 5 : %d modeles ajoutes (marquage, jointure, %d glissieres, %d poses)\n", @AJ / 2, scalar @RAILS, scalar @POSER;

# matériaux nouveaux pour le circuit : ajoutés au PACLOG (avec leurs textures) avant la ligne du PLM
{ my $PLG = 'PACLOG/LEVELS/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PACLOG'; local $/ = "\r\n";
  open(my $h, '<:raw', "$DST/$PLG") or die "$DST/$PLG: $!\n"; chomp(my @pl = <$h>); close $h; my %have = map { $_ => 1 } @pl;
  open($h, '<:raw', "$DST/$MP") or die; my $psi = do { local $/; <$h> }; close $h; my @n;
  for my $pma (sort { $a cmp $b } keys %{{ map { $_ => 1 } $psi =~ m{(DATA:/[\x21-\x7e]+?\.PMA)}g }}) { next if $have{$pma};
      (my $f = $pma) =~ s{^DATA:/}{out/WIN32/}; open(my $p, '<:raw', $f) or die "$f : materiau introuvable\n"; my $d = do { local $/; <$p> }; close $p;
      push @n, grep { !$have{$_}++ } ($d =~ m{(DATA:/[\x21-\x7e]+?\.PTX)}g), $pma }
  die "$PLG : derniere ligne inattendue\n" unless $pl[-1] =~ /TRACK_CLYPSE_1\.PLM$/; splice(@pl, -1, 0, @n);
  open($h, '>:raw', "$DST/$PLG") or die; print $h map { "$_\r\n" } @pl; close $h; printf "PACLOG : %d ressources ajoutees\n", scalar @n }

# boîtes de collision des glissières (comme Rail_G de placer.pl : 0,3 x 1,5 m, groupe 0, métal), une par
# morceau de 12 m de chaque polyligne
{ my (@radd, @rset); my $nb = 0;
  for my $p (@RPTS) { my ($s0, $r0, $s1, $r1) = @$p; my $n = int(($s1 - $s0) / 12 + 0.999);
      for my $j (0 .. $n - 1) { my ($sa, $sb) = ($s0 + ($s1 - $s0) * $j / $n, $s0 + ($s1 - $s0) * ($j + 1) / $n);
          my @a = W($sa, $r0 + ($r1 - $r0) * ($sa - $s0) / ($s1 - $s0), 0); my @b = W($sb, $r0 + ($r1 - $r0) * ($sb - $s0) / ($s1 - $s0), 0);
          my ($sm) = ($sa + $sb) / 2; my (undef, undef, undef, undef, $pe, $e) = at($sm);
          my $lg = sqrt(($b[0] - $a[0])**2 + ($b[1] - $a[1])**2); my $cap = atan2($b[1] - $a[1], $b[0] - $a[0]) * $deg;
          my $name = sprintf 'Bretelle_Rail_%03d', $nb++; my $id = sprintf '%08x', unpack('N', md5("ghostrider/$name"));
          push @radd, sprintf('#bbdf45a3>#c66920d5:%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, ($a[0] + $b[0]) / 2 - $PS[0], ($a[1] + $b[1]) / 2 - $PS[1], ($a[2] + $b[2]) / 2 + 0.75 - $PS[2],
              -atan2($e, 1) * $deg, -atan2($pe, 1) * $deg, $cap, $id);
          push @rset, sprintf('#%s:Size=%.4f;0.3000;1.5000', $id, $lg + 0.2), "#$id:CollisionGroup=0", "#$id:Physics Material=DATA:/PHYSICALMATERIAL/CCAMCBLOCKMETALFENCE.PMC" } }
  plm('add', "$DST/$TRK", "$TMP/bre.2", @radd); plm('set', "$TMP/bre.2", "$DST/$TRK", @rset); unlink "$TMP/bre.2";
  printf "glissieres de la bretelle : %d boites de collision\n", $nb }

# --- tracé de course recalé et dévié (IOM_SNAEFELL.PLM) : points enfants des courbes Main_Clypse_* et
# AI_Clypse_* (comme placer.pl) et leurs SplineCP, par deplacer() (plus haut).
my $MAINP = 'LEVELS/IOM_SNAEFELL/IOM_SNAEFELL.PLM';
my @COURBES = (773406226, 1269448611, 289312596, 279219971, 3459060469, 1636805801, 2036865718, 766400355, 1468570116, 1317643137);
my $m = TT3::read_plm("$DST/$MAINP"); my %kids; push @{ $kids{ $_->{parent} } }, $_ for @{ $m->{nodes} };
my @mset; my ($np, $ncp) = (0, 0);
for my $id (@COURBES) { $m->{byid}{$id} or die "courbe $id introuvable\n";
    for my $k (@{ $kids{$id} || [] }) { my ($ox, $oy, $oz, $a) = repere($m, $m->{byid}{ $k->{parent} }); die "courbe tournee\n" if abs($a) > 1e-6;
        my @w = ($ox + $k->{t}[0], $oy + $k->{t}[1], $oz + $k->{t}[2]); my ($x, $y, $z, $dc) = deplacer(@w);
        push @mset, sprintf('#%08x:pos=%.3f,%.3f,%.3f', $k->{id}, $x - $ox, $y - $oy, $z - $oz);
        push @mset, sprintf('#%08x:rot=0,0,%.3f', $k->{id}, $k->{t}[5] + $dc) if grep { abs($_) > 1e-4 } @{ $k->{t} }[3 .. 5]; $np++ } }
my $dump = `perl tools/plm.pl dump '$DST/$MAINP'`;
for my $id (@COURBES) { my $name = $m->{byid}{$id}{name}; my ($blk) = $dump =~ /\] \Q$name\E\n(.*?)(?=\n\s{0,6}\[#)/s or die "$name : bloc introuvable\n";
    my @cp = $blk =~ /^\s+Position = ([-\d.e]+);([-\d.e]+);([-\d.e]+)$/mg;
    for my $j (0 .. @cp / 3 - 1) { my ($x, $y, $z) = deplacer(@cp[3 * $j .. 3 * $j + 2]);
        push @mset, sprintf('#%08x:Spline.SplineCP[%d].Position=%.4f;%.4f;%.4f', $id, $j, $x, $y, $z); $ncp++ } }
# lumières des lampadaires reculés (placer.pl : Lampadaire_N_<s>, sous la tête, parent sans rotation)
my %LUM = map { (sprintf('Lampadaire_N_%05d', $_) => $_) } @LAMPES;
for my $n (@{ $m->{nodes} }) { my $sl = $LUM{ $n->{name} } // next; my (undef, undef, undef, $c, undef, $e) = at($sl); my $cr = $c / $deg;
    push @mset, sprintf('#%08x:pos=%.3f,%.3f,%.3f', $n->{id}, $n->{t}[0] + $RECUL * sin($cr), $n->{t}[1] - $RECUL * cos($cr), $n->{t}[2] + $RECUL * $e); delete $LUM{ $n->{name} } }
die "lumieres de lampadaire introuvables : @{[ sort keys %LUM ]}\n" if %LUM;
# v13 : lumières des lampadaires de la voie de sortie (comme placer.pl : copies du projecteur du garage,
# 3,6 m vers la voie depuis le pied, 11 m de haut)
my $limbo = $m->{byid}{ hex '3be2e44d' } or die "Limbo introuvable\n"; my @LB = @{ $limbo->{t} }[0 .. 2]; my @ladd;
for my $s (@LAMPES_SORTIE) { my @w = W($s, $LAT_LAMPE + 3.6, 11); my $name = sprintf 'Bretelle_Lampadaire_%05d', $s; my $id = sprintf '%08x', unpack('N', md5("ghostrider/$name"));
    push @ladd, sprintf('#e47a71e0>#d769ded9:%s:%.3f,%.3f,%.3f:0,0,0:%s', $name, map({ $w[$_] - $LB[$_] } 0 .. 2), $id);
    push @mset, map { "#$id:$_" } 'LightLayer=1', 'Radius=30', 'Intensity=30', 'InnerCone=120', 'OuterCone=170', 'CastShadows=0', 'Use Temperature=0', 'Color=1;0.85;0.6;1' }
plm('add', "$DST/$MAINP", "$TMP/main.0", @ladd);
plm('set', "$TMP/main.0", "$TMP/main.1", @mset); run("mv '$TMP/main.1' '$DST/$MAINP'"); unlink "$TMP/main.0";
printf "trace de course recale : %d points, %d SplineCP\n", $np, $ncp;
