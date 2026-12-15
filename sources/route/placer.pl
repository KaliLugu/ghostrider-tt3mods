#!/usr/bin/perl
# Place la course Clypse section 1 sur l'axe d'autoroute genere par tools/trace.pl.
# Appele par construire.sh (depuis la racine du depot) :
#   perl -Itools out/mods/autoroute/placer.pl TRACE.TXT CIRCUIT_SRC CIRCUIT_DST PRINCIPAL_SRC PRINCIPAL_DST NB_TRONCONS
#
# Generalise la construction du mod ligne_droite (piste droite) a un axe quelconque :
#   - trace de course (courbes Main_Clypse_* et AI_Clypse_*, PLM principal) pose sur l'axe ;
#   - depart (grille, file, decors) : sur la ligne droite du debut de l'axe, comme ligne_droite ;
#   - arrivee et decors de fin, cameras d'intro : projetes sur l'axe ;
#   - sol : la plateforme du stand + des copies (plm.pl add), boites de 3,6 m tous les 3 m, tournees du cap,
#     inclinees de la pente et du devers ;
#   - les 13 bandes de bitume portent chacune son troncon plie (AUTOROUTE_Tnn.PSI) ;
#   - une lumiere (copie d'un projecteur du garage) sous la tete de chaque lampadaire.
# Version GhostRider (copie de autoroute/placer.pl) : axe de 18,9 km (Zones.pm), troncons 14 et suivants portes
# par des copies de l'ambulance, lampadaires absents des passages couverts, murs du tunnel de 6 m.
use strict; use warnings; use TT3; use Zones; use Digest::MD5 qw(md5);
my ($tr, $tsrc, $tdst, $psrc, $pdst, $NT, $extra, $vehf) = @ARGV;    # extra : lumieres du decor, "x y z" monde par ligne ; vehf : types de vehicules (vehicules.pl)
die "arguments manquants\n" unless $NT;
my $PI = 3.14159265358979; my $deg = 180 / $PI;
my ($Y, $Z, $X0, $LEN) = (-9792, 140, -4096, $Zones::LONG);        # debut de l'axe (ligne droite du depart, a plat)
my ($A, $B) = (-4000, $ENV{AUTOROUTE_B} || 8100);                               # trace de course : de x = A a x = B en equivalent ligne droite
my $SEG = $LEN / $NT;
my $RL = -6.5;            # course sur la chaussee de gauche (2 x 3 voies, on roule a gauche) : axe de la chaussee a 6,5 m a gauche du terre-plein

# --- axe
my @T; open(my $tf, '<', $tr) or die "$tr: $!\n"; while (<$tf>) { next if /^#/; my @v = split; $T[$v[0]] = [@v[1 .. 6]] } close $tf;
die "$tr: axe trop court\n" if $#T < int $LEN;
die "$tr: le debut de l'axe doit etre la droite y = $Y, z = $Z\n" if grep { abs($T[$_][1] - $Y) > 0.01 || abs($T[$_][2] - $Z) > 0.01 || abs($T[$_][3]) > 1e-3 } 0 .. 2300;
sub at { my $s = shift; $s = 0 if $s < 0; $s = $#T if $s > $#T; my $i = int($s); $i = $#T - 1 if $i >= $#T; my $f = $s - $i; my ($a, $b) = @T[$i, $i + 1];
    (map({ $a->[$_] + $f * ($b->[$_] - $a->[$_]) } 0 .. 2), $a->[3] + $f * ((($b->[3] - $a->[3] + 540) % 360) - 180), map { $a->[$_] + $f * ($b->[$_] - $a->[$_]) } 4, 5) }   # x y z cap pente devers
sub W { my ($s, $r, $h) = @_; my ($x, $y, $z, $c, $p, $e) = at($s); my $cr = $c / $deg;            # r : a droite
    if ($s < 0 || $s > $#T) { my $o = $s < 0 ? $s : $s - $#T; $x += $o * cos($cr); $y += $o * sin($cr); $z += $o * $p }   # hors de l'axe : prolonge en ligne droite
    ($x + $r * sin($cr), $y - $r * cos($cr), $z + $h + $r * $e, $c) }

# --- trace d'origine (meme lecture que ligne_droite/construire.sh)
my $plm = TT3::read_plm($psrc); my %kids; push @{ $kids{ $_->{parent} } }, $_ for @{ $plm->{nodes} };
sub wpos { my $n = shift; my @p = (0, 0, 0);
    while ($n) { die "rotation inattendue sur $n->{name}\n" if $n->{parent} && $kids{ $n->{id} } && grep { abs($_) > 1e-4 } @{ $n->{t} }[3 .. 5];
        $p[$_] += $n->{t}[$_] for 0 .. 2; $n = $n->{parent} ? $plm->{byid}{ $n->{parent} } : undef } @p }
my @MAIN = (773406226, 1269448611, 289312596, 279219971, 3459060469);
my @AI   = (1636805801, 2036865718, 766400355, 1468570116, 1317643137);
my (@path, %seg);
for my $i (0 .. $#MAIN) { my @k = @{ $kids{ $MAIN[$i] } or die "courbe $MAIN[$i] introuvable\n" }; my $first = @path;
    for my $c (@k) { my @p = wpos($c); my $s = @path ? $path[-1][3] + sqrt(($p[0]-$path[-1][0])**2 + ($p[1]-$path[-1][1])**2 + ($p[2]-$path[-1][2])**2) : 0; push @path, [@p, $s] }
    $seg{ $MAIN[$i] } = [$first, $#path]; $seg{ $AI[$i] } = [$first, $#path] }
my $S = $path[-1][3]; my $k = ($B - $A) / $S;
my $J = $A + $k * $path[ $seg{1269448611}[0] ][3];                      # ligne de depart (x, sur la droite du debut)
die sprintf("ligne de depart en x = %.0f hors de la droite du debut\n", $J) if $J - $X0 > 2300;
sub head { my ($a, $b) = @_; atan2(-($b->[0] - $a->[0]), $b->[1] - $a->[1]) * $deg }
sub proj { my ($p, $i0, $i1) = @_; my @best = (9e30);
    for my $i ($i0 .. $i1 - 1) { my ($a, $b) = @path[$i, $i + 1]; my @d = map { $b->[$_] - $a->[$_] } 0, 1; my $l2 = $d[0]**2 + $d[1]**2 or next;
        my $t = (($p->[0] - $a->[0]) * $d[0] + ($p->[1] - $a->[1]) * $d[1]) / $l2; $t = 0 if $t < 0; $t = 1 if $t > 1;
        my @q = map { $a->[$_] + $t * ($b->[$_] - $a->[$_]) } 0 .. 2; my $e = ($p->[0] - $q[0])**2 + ($p->[1] - $q[1])**2; next unless $e < $best[0];
        my $l = sqrt $l2; my $left = (-$d[1] * ($p->[0] - $a->[0]) + $d[0] * ($p->[1] - $a->[1])) / $l;
        @best = ($e, $a->[3] + $t * ($b->[3] - $a->[3]), $left, $p->[2] - $q[2], head($a, $b)) } @best[1 .. 4] }
sub rs { $A - $X0 + $k * shift }                                         # abscisse du trace d'origine -> abscisse de l'axe
sub place { my ($p, $rz, $i0, $i1) = @_; my ($s, $left, $dz, $h) = proj($p, $i0, $i1);
    $left = 4.5 if $left > 4.5; $left = -4.5 if $left < -4.5; my ($x, $y, $z, $c) = W(rs($s), $RL - $left, $dz);
    return ($x, $y, $z, defined $rz ? $rz + ($c - 90 - $h) : undef) }
my @pset;
for my $sp (@MAIN, @AI) { my ($i0, $i1) = @{ $seg{$sp} }; my $main = grep { $_ == $sp } @MAIN;
    for my $c (@{ $kids{$sp} }) { my @t = @{ $c->{t} }; my @w = wpos($c);
        my ($x, $y, $z, $rz) = $main ? do { my ($s) = proj(\@w, $i0, $i1); my @r = W(rs($s), $RL, 0); my (undef, undef, undef, $h) = proj(\@w, $i0, $i1); (@r[0 .. 2], defined $t[5] ? $t[5] + ($r[3] - 90 - $h) : undef) } : place(\@w, $t[5], $i0, $i1);
        push @pset, sprintf('#%08x:pos=%.3f,%.3f,%.3f', $c->{id}, $x - ($w[0] - $t[0]), $y - ($w[1] - $t[1]), $z - ($w[2] - $t[2]));
        push @pset, sprintf('#%08x:rot=0,0,%.3f', $c->{id}, $rz) if grep { abs($_) > 1e-4 } @t[3 .. 5] } }
# SplineCP : la courbe telle que l'editeur la manipule (composant Spline), positions monde,
# distincte des points enfants (nombre et emplacement differents). Laissee a l'ancienne place
# en version 12 : blocage du jeu 2,5 km avant l'arrivee (passage de Main_Clypse_3 a _4).
# Meme calcul que les enfants, projection sur tout le trace (certains points debordent sur la
# courbe voisine), prolongee aux deux bouts ; Main : exactement sur l'axe ; AI : decalage garde.
my $dump = `perl tools/plm.pl dump '$psrc'`; my $ncp = 0;
sub wproj { my ($p) = @_; my ($s, $left, $dz) = proj($p, 0, $#path);
    if ($s <= 0 || $s >= $path[-1][3]) { my ($a, $b) = $s <= 0 ? @path[0, 1] : @path[-2, -1]; my @d = map { $b->[$_] - $a->[$_] } 0, 1; my $l = sqrt($d[0]**2 + $d[1]**2);
        my $q = $s <= 0 ? $a : $b; $s += (($p->[0] - $q->[0]) * $d[0] + ($p->[1] - $q->[1]) * $d[1]) / $l }
    ($s, $left, $dz) }
for my $sp (@MAIN, @AI) { my $name = $plm->{byid}{$sp}{name}; my ($blk) = $dump =~ /\] \Q$name\E\n(.*?)(?=\n\s{0,6}\[#)/s or die "$name : bloc introuvable\n";
    my @cp = $blk =~ /^\s+Position = ([-\d.e]+);([-\d.e]+);([-\d.e]+)$/mg; my $main = grep { $_ == $sp } @MAIN;
    for my $j (0 .. @cp / 3 - 1) { my ($s, $left, $dz) = wproj([@cp[3 * $j .. 3 * $j + 2]]);
        if ($main) { ($left, $dz) = (0, 0) } else { $left = 4.5 if $left > 4.5; $left = -4.5 if $left < -4.5 }
        my ($x, $y, $z) = W(rs($s), $RL - $left, $dz); push @pset, sprintf('#%08x:Spline.SplineCP[%d].Position=%.4f;%.4f;%.4f', $sp, $j, $x, $y, $z); $ncp++ } }
printf "SplineCP : %d positions deplacees\n", $ncp;
printf "trace de course : %.0f m de courbes sur %.0f m d'axe, depart en x = %.1f, arrivee de la section en s = %.0f\n", $S, $B - $A, $J, rs($path[ $seg{3459060469}[0] + 51 ][3]);

# --- lumieres : copies d'un projecteur du garage (Lighting_BikeStup, scene Limbo), sous chaque lampadaire
my $limbo = $plm->{byid}{ hex '3be2e44d' } or die "Limbo introuvable\n"; my @L = @{ $limbo->{t} }[0 .. 2];
my (@ladd, @lset);
for my $i (0 .. $NT - 1) { for my $j (0 .. 15) { my $s = $i * $SEG + 60 * $j; next if $s < 1400 || Zones::couvert($s); my $col = Zones::lampe($s);
    for my $side ([N => -10.9], [S => 10.9]) { my @w = W($s, $side->[1], 11); my $name = sprintf 'Lampadaire_%s_%05d', $side->[0], $s; my $id = unpack('N', md5($name));
        push @ladd, sprintf('#e47a71e0>#d769ded9:%s:%.3f,%.3f,%.3f:0,0,0:%08x', $name, map({ $w[$_] - $L[$_] } 0 .. 2), $id);
        push @lset, map { sprintf("#%08x:%s", $id, $_) } 'LightLayer=1', 'Radius=30', 'Intensity=30', 'InnerCone=120', 'OuterCone=170', 'CastShadows=0', 'Use Temperature=0', "Color=$col" } } }
if ($extra && -f $extra) { open(my $h, '<', $extra) or die "$extra: $!\n"; my $n = 0;     # v19 : aire d'autoroute, zone industrielle
    while (<$h>) { my @w = split or next; my $name = sprintf 'Lumiere_Decor_%03d', $n++; my $id = unpack('N', md5($name));
        push @ladd, sprintf('#e47a71e0>#d769ded9:%s:%.3f,%.3f,%.3f:0,0,0:%08x', $name, map({ $w[$_] - $L[$_] } 0 .. 2), $id);
        push @lset, map { sprintf("#%08x:%s", $id, $_) } 'LightLayer=1', 'Radius=' . ($w[5] // 35), 'Intensity=' . ($w[4] // 35), 'InnerCone=120', 'OuterCone=170', 'CastShadows=0', 'Use Temperature=0', 'Color=' . ($w[3] // '1;0.9;0.75;1') } }
# --- v22 : trafic. Vehicules immobiles sur les 6 voies, modele AUTOROUTE_V_<TYPE> (vehicules.pl : avant
# vers -y, feux emissifs integres). v22b : vehicules dans le PLM du CIRCUIT (copies de l'ambulance
# #182978f6, Mesh seul, sous PROPS, parent ni decale ni tourne), comme les troncons : leurs ressources
# sont dans le PACLOG du circuit. En v22a, copies de la voiture de la banque PUBLIC du PLM principal
# (sous le garage) : rien ne s'affichait. Un phare reel par vehicule, dans le PLM principal (seul a
# avoir des projecteurs a copier), place en monde. Voies a 3, 6,5 et 10 m de l'axe ; chaussee de
# gauche (r < 0) dans le sens de la course, celle de droite en sens inverse ; voie lente au bord,
# camions sur la voie lente seulement. Pas de collision (Mesh seul).
my (@vadd, @vlum, @vset, @vlset);
if ($vehf && -f $vehf) { open(my $h, '<', $vehf) or die "$vehf: $!\n"; my @ty;
    while (<$h>) { my ($n, $psi, $pf, $pr, $yf, $yr, $hw, $zf, $w) = split or next; push @ty, { n => $n, psi => $psi, pf => $pf, pr => $pr, yf => $yf, zf => $zf, w => $w } } close $h;
    my @car = grep { $_->{n} !~ /^TRUCK/ } @ty; my @trk = grep { $_->{n} =~ /^TRUCK/ } @ty;
    my @COUL = ('0.6875;0.6875;0.6875;1', '0.1016;0.1016;0.1016;1', '0.0256;0.0571;0.1172;1', '0.2266;0.0336;0.0336;1',
                '0.0289;0.0938;0.0234;1', '0.8828;0.8828;0.8828;1', '0.30;0.30;0.32;1');           # teintes de la banque PUBLIC
    my $pick = sub { my $tot = 0; $tot += $_->{w} for @_; my $r = rand $tot; for (@_) { return $_ if ($r -= $_->{w}) < 0 } $_[-1] };
    srand(22); my $nv = 0;
    for my $sens (1, -1) {                                                   # 1 : sens de la course (r < 0) ; -1 : sens inverse
        my $s = $sens > 0 ? 2500 : $Zones::FIN;                                    # sens de la course : apres la grille de depart
        while (1) { $s += $sens * (120 + rand 330); last if $s < 250 || $s > $Zones::FIN;
            my $voie = rand() < 0.5 ? 10 : rand() < 0.7 ? 6.5 : 3;           # distance a l'axe : lente, centrale, rapide
            my $t = $voie == 10 && rand() < 0.35 && @trk ? $pick->(@trk) : $pick->(@car);
            my $r = -$sens * $voie; my ($x, $y, $z, $c) = W($s, $r, 0); my (undef, undef, undef, undef, $p, $e) = at($s);
            my ($rx, $ry, $rz) = $sens > 0 ? (-atan2($p, 1) * $deg, atan2($e, 1) * $deg, $c + 90) : (atan2($p, 1) * $deg, -atan2($e, 1) * $deg, $c - 90);
            my $name = sprintf 'Trafic_%s_%05d_%03d', $sens > 0 ? 'A' : 'B', $s, $voie * 10; my $id = sprintf '%08x', unpack('N', md5("autoroute/$name"));   # v23 : la voie (dm) dans le nom sert a la DLL du trafic (trafic/)
            push @vadd, sprintf('#182978f6>#bd0198da:%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, $x, $y, $z, $rx, $ry, $rz, $id);
            push @vset, "#$id:scale=1,1,1", "#$id:Visible=1", "#$id:ResourceID=$t->{psi}", "#$id:MaxVisibleDistance=1500", "#$id:ForceStaticBoundVolumes=0", "#$id:Custom Vector4=$COUL[int rand @COUL]";
            # feux visibles : deux objets au meme endroit, non teintes (v22e : couleur et eclat dans leurs materiaux, vehicules.pl)
            for my $fx ([F => $t->{pf}, '1;1;1;1'], [R => $t->{pr}, '1;1;1;1']) { my ($k, $psi, $col) = @$fx;
                my $fid = sprintf '%08x', unpack('N', md5("autoroute/$name/$k"));
                push @vadd, sprintf('#182978f6>#bd0198da:%s_%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, $k, $x, $y, $z, $rx, $ry, $rz, $fid);
                push @vset, "#$fid:scale=1,1,1", "#$fid:Visible=1", "#$fid:ResourceID=$psi", "#$fid:MaxVisibleDistance=3000", "#$fid:ForceStaticBoundVolumes=0", "#$fid:Custom Vector4=$col", "#$fid:CastCascadedShadow=0" }
            # v22e : projecteurs (phares qui eclairent la route) retires a la demande : on veut voir les feux, pas
            # l'eclairage. Les remettre : AUTOROUTE_PHARES_REELS=1 bash construire.sh
            # phare : -Z local, tourne de -80 deg autour de x -> vers l'avant (-y du vehicule), 10 deg sous l'horizontale (v22c ; ordre des rotations Rz.Ry.Rx confirme par les projecteurs du garage), puis du cap du vehicule
            if ($ENV{AUTOROUTE_PHARES_REELS}) {
            my $lid = sprintf '%08x', unpack('N', md5("autoroute/$name/phare")); my $ly = $t->{yf} + 0.3; my $a = $rz / $deg;
            push @vlum, sprintf('#e47a71e0>#d769ded9:%s_Phare:%.3f,%.3f,%.3f:-80,0,%.4f:%s', $name, $x - $ly * sin($a) - $L[0], $y + $ly * cos($a) - $L[1], $z + $t->{zf} - $L[2], $rz, $lid);
            push @vlset, map { "#$lid:$_" } 'LightLayer=1', 'Radius=80', 'Intensity=80', 'InnerCone=40', 'OuterCone=80', 'CastShadows=0', 'Use Temperature=0', 'Color=1;0.95;0.85;1';
            }
            $nv++ } }
    printf "trafic : %d vehicules (%d types)\n", $nv, scalar @ty }
run('set', $psrc, "$pdst.1", @pset); run('add', "$pdst.1", "$pdst.2", @ladd, @vlum); run('set', "$pdst.2", $pdst, @lset, @vlset); unlink "$pdst.1", "$pdst.2";
printf "lumieres : %d (dont %d phares de vehicules)\n", @ladd + @vlum, scalar @vlum;

# --- circuit
my $trk = TT3::read_plm($tsrc);
my $XS = $J - 7.3; my @PS = ($A - 500, $Y - 100, $Z);
my $tg = -40.055; my @G = ($XS - 9.833, $Y - 5.3 - $RL, $Z - 1.55);       # grille sur la chaussee de gauche
sub loc { my ($x, $y, $z) = @_; my $a = -$tg / $deg; my ($dx, $dy) = ($x - $G[0], $y - $G[1]);
    sprintf('%.4f,%.4f,%.4f', $dx * cos($a) - $dy * sin($a), $dx * sin($a) + $dy * cos($a), $z - $G[2]) }
my @set = (
    sprintf('#9d628485:pos=%.3f,%.3f,%.3f', @G), "#9d628485:rot=0,0,$tg",
    sprintf('#fc9838ee:pos=%.3f,%.3f,%.3f', $J, $Y - $RL, $Z), '#fc9838ee:rot=0,0,90',
    'RaceInitializer:Distance Respawn Enable =1', 'RaceInitializer:Reverse Respawn Enable =1',
    'RaceInitializer:Reverse Time Before Respawn=5', 'RaceInitializer:Spline Square Distance Respawn=15',
    sprintf('#c66920d5:pos=%.3f,%.3f,%.3f', @PS));
push @set, map { ("#$_:Distance Road Normals=", "#$_:Road Normals=1,0.0000;0.0000;1.0000") } qw(89a83d48 388160e1 2ba3989e c3644007 42822ceb 5474fdc3);
my ($d0, $d1) = ($seg{773406226}[0], $seg{1269448611}[1]); my ($f0, $f1) = @{ $seg{3459060469} };
for my $e (['33d697b1', $f0, $f1], ['5f19aada', $f0, $f1], ['4f3016d0', $f0, $f1], ['08b2ed4b', $f0, $f1],
           ['64ad5bf9', $d0, $d1], ['cab4e013', $d0, $d1], ['2df3ecb5', $d0, $d1], ['e5b67aa0', $d0, $d1]) {
    my $n = $trk->{byid}{ hex $e->[0] } or die "entite $e->[0] introuvable\n"; my @t = @{ $n->{t} };
    my @o = (0, 0, 0); my $a = $n->{parent} ? $trk->{byid}{ $n->{parent} } : undef;
    while ($a) { die "parent tourne pour $e->[0]\n" if grep { abs($_) > 1e-4 } @{ $a->{t} }[3 .. 5]; $o[$_] += $a->{t}[$_] for 0 .. 2; $a = $a->{parent} ? $trk->{byid}{ $a->{parent} } : undef }
    my ($x, $y, $z, $rz) = place([map { $t[$_] + $o[$_] } 0 .. 2], $t[5], $e->[1], $e->[2]);
    my ($rx, $ry) = map { abs($_) < 10 ? 0 : $_ } @t[3, 4];
    push @set, sprintf('#%s:pos=%.3f,%.3f,%.3f', $e->[0], $x - $o[0], $y - $o[1], $z - $o[2]), sprintf('#%s:rot=%.4f,%.4f,%.3f', $e->[0], $rx, $ry, $rz) }
# bitume : un troncon plie par bande, objet au milieu du troncon, tourne du cap - 90
my @dec = qw(7cf107c4 0f8b4e1a 06e92d1c e6cc61f6 e19eef35 24318bb4 9ab6c499 7964bada 55ce1c2b 6562a729);
my @veh = qw(182978f6 e759dda2 f2952190); my @padd; @pset = ();
for my $i (0 .. $NT - 1) { my ($x, $y, $z, $c) = W(($i + 0.5) * $SEG, 0, 0); my $psi = sprintf 'DATA:/GRAPH/ROADS/TARMAC_LARGE/AUTOROUTE_T%02d.PSI', $i + 1;
    my $a = $i < @dec ? $dec[$i] : $veh[$i - @dec];
    if ($i >= @dec + @veh) { my $name = sprintf 'Troncon_%02d', $i + 1; my $id = sprintf '%08x', unpack('N', md5("ghostrider/$name"));      # troncons en plus : copies de l'ambulance (comme les vehicules, vues en jeu)
        push @padd, sprintf('#182978f6>#bd0198da:%s:%.3f,%.3f,%.3f:0,0,%.4f:%s', $name, $x, $y, $z, $c - 90, $id); push @pset, "#$id:scale=1,1,1", "#$id:ResourceID=$psi", "#$id:MaxVisibleDistance=100000"; next }
    if ($i < @dec) { push @set, "#$a:pos=" . loc($x, $y, $z), sprintf('#%s:rot=0,0,%.4f', $a, $c - 90 - $tg) }
    else { my $n = $trk->{byid}{ hex $a }; for (my $p = $n->{parent} ? $trk->{byid}{ $n->{parent} } : undef; $p; $p = $p->{parent} ? $trk->{byid}{ $p->{parent} } : undef) {
               die "parent decale ou tourne pour $a\n" if grep { abs($_) > 1e-4 } @{ $p->{t} }[0 .. 5] }
           push @set, sprintf('#%s:pos=%.3f,%.3f,%.3f', $a, $x, $y, $z), sprintf('#%s:rot=0,0,%.4f', $a, $c - 90) }
    push @set, "#$a:scale=1,1,1", "#$a:ResourceID=$psi", "#$a:MaxVisibleDistance=100000" }
# sol : boites de 3,6 m tous les 3 m (recouvrement 0,6 m), 31 m de large, 0,5 m d'epaisseur, dessus = chaussee.
# v18 : 12 m auparavant ; avec le devers qui varie, une boite plate s'ecarte de la chaussee tordue
# et chaque jointure fait une marche (distance a l'axe x variation du devers par metre x pas).
my $LB = 3; my $NB = int($LB > 0 ? ($LEN + $LB - 1) / $LB : 0); my @add;
for my $j (0 .. $NB - 1) { my $s = ($j + 0.5) * $LB; my ($x, $y, $z, $c, $p, $e) = at($s);
    my @v = (sprintf('%.3f,%.3f,%.3f', $x - $PS[0], $y - $PS[1], $z - 0.25 - $PS[2]), sprintf('%.4f,%.4f,%.4f', -atan2($e, 1) * $deg, -atan2($p, 1) * $deg, $c));
    if ($j == 0) { push @set, "#bbdf45a3:pos=$v[0]", "#bbdf45a3:rot=$v[1]"; next }
    my $name = sprintf 'Sol_%04d', $j; my $id = unpack('N', md5("autoroute/$name"));
    push @add, "#bbdf45a3>#c66920d5:$name:$v[0]:$v[1]:" . sprintf('%08x', $id) }
push @set, '#bbdf45a3:Size=3.6000;31.0000;0.5000', '#bbdf45a3:CollisionGroup=8', '#bbdf45a3:Physics Material=DATA:/PHYSICALMATERIAL/CCAMCBLOCKTARMAC.PMC';
# murs invisibles (v16) : glissieres (a 14,0 m de l'axe, 1,5 m de haut) et terre-plein central (beton, 1 m),
# boites de la meme suite que le sol, decalees dans le repere de la chaussee (Rz.Ry.Rx), groupe de
# collision 0 comme les murs des tuiles.
my @MURS = (['Rail_G', 14.15, 0.75, '12.6000;0.3000;1.5000', 'CCAMCBLOCKMETALFENCE'], ['Rail_D', -14.15, 0.75, '12.6000;0.3000;1.5000', 'CCAMCBLOCKMETALFENCE'],
            ['TPC', 0, 0.5, '12.6000;0.6000;1.0000', 'CCAMCBLOCKROCK']);
my @mset;
my $LM = 12; my $NM = int(($LEN + $LM - 1) / $LM);                       # murs : pas de 12 m
for my $j (0 .. $NM - 1) { my $s = ($j + 0.5) * $LM; my ($x, $y, $z, $c, $p, $e) = at($s);
    my ($g, $b, $a) = (-atan2($e, 1), -atan2($p, 1), $c / $deg);                 # Rx, Ry, Rz (radians)
    my ($cx, $sx, $cy, $sy, $cz, $sz) = (cos $g, sin $g, cos $b, sin $b, cos $a, sin $a);
    for my $m (@MURS) { my ($nm, $ly, $lz, $size, $pmc) = @$m; if ($s > $Zones::TA && $s < $Zones::TB) { $lz = 3; $size =~ s/[\d.]+$/6.0000/ }                  # decalage local (0, ly, lz) : y = gauche
        my @o = ($ly * ($cz * $sy * $sx - $sz * $cx) + $lz * ($cz * $sy * $cx + $sz * $sx),
                 $ly * ($sz * $sy * $sx + $cz * $cx) + $lz * ($sz * $sy * $cx - $cz * $sx),
                 $ly * ($cy * $sx) + $lz * ($cy * $cx));
        my $name = sprintf '%s_%04d', $nm, $j; my $id = sprintf '%08x', unpack('N', md5("autoroute/$name"));
        push @add, sprintf('#bbdf45a3>#c66920d5:%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, $x + $o[0] - $PS[0], $y + $o[1] - $PS[1], $z + $o[2] - $PS[2], $g * $deg, $b * $deg, $c, $id);
        push @mset, "#$id:Size=$size", "#$id:CollisionGroup=0", "#$id:Physics Material=DATA:/PHYSICALMATERIAL/$pmc.PMC" } }
run('set', $tsrc, "$tdst.1", @set); run('add', "$tdst.1", "$tdst.2", @add, @vadd, @padd); run('set', "$tdst.2", $tdst, @mset, @vset, @pset); unlink "$tdst.1", "$tdst.2";
printf "murs : %d boites (glissieres et terre-plein)\n", scalar @mset / 3;
printf "sol : %d boites de %d m\n", $NB, $LB;

sub run { my ($cmd, $in, $out, @m) = @_;                                  # plm.pl, en passant les modifications par un fichier (trop nombreuses pour la ligne de commande)
    my $f = "$out.args"; open(my $h, '>', $f) or die "$f: $!\n"; print $h map { "$_\n" } @m; close $h;
    system("perl tools/plm.pl $cmd '$in' '$out' '\@$f' | tail -1") == 0 or die "plm.pl $cmd a echoue\n"; unlink $f }
