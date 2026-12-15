#!/usr/bin/perl
# Trafic de GhostRider en plus de celui du mod autoroute : collision, projecteurs, feux arrière.
# À lancer depuis la racine de tt3-decomp (outils tools/plm.pl, p3d2obj.pl, p3dpatch.pl) :
#   perl -Itools ../ghostrider-tt3mods/sources/trafic_plus.pl \
#       out/mods/autoroute/WIN32 ../ghostrider-tt3mods/archive/fichiers/WIN32 DOSSIER_TMP
# Lit les fichiers du mod autoroute (jamais modifiés) et écrit dans l'archive de GhostRider :
#   - TRACK_CLYPSE_1.PLM : une boîte de collision par véhicule, `Trafic_<...>_C<avant>_<haut>`,
#     copie de la plate-forme du stand (#bbdf45a3, RigidBody + BoxCollider) passée en Kinematic ;
#   - IOM_SNAEFELL.PLM : un projecteur avant `_P<avant>_<haut>` et une lumière rouge arrière
#     `_Q<arriere>_<haut>` par véhicule, copies du projecteur du garage (#e47a71e0), comme les
#     lampadaires de placer.pl ;
#   - feux arrière : (v8 à v16 : feux_texture.pl, retiré en v17, voitures vertes en jeu) ; les verres
#     ajoutés par autoroute (`_R`, mal intégrés) sont masqués (Visible = 0).
# Décalages en cm dans le repère du véhicule : trafic.dll les lit dans le nom et déplace ces
# acteurs avec le véhicule (et le corps physique des boîtes).
use strict; use warnings; use TT3; use Digest::MD5 qw(md5);
my ($SRC, $DST, $TMP) = @ARGV; die "usage: $0 AUTOROUTE/WIN32 ARCHIVE/WIN32 TMP\n" unless $TMP;
mkdir $TMP;
my $TRK = 'LEVELS/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PLM';
my $MAIN = 'LEVELS/IOM_SNAEFELL/IOM_SNAEFELL.PLM';

# Dimensions des modèles AUTOROUTE_V_<TYPE> (p3d2obj, repère de vehicules.pl : avant vers -y, sol
# en z = 0) : demi-largeur, y avant, y arrière, hauteur ; hauteur des phares et des feux arrière.
my %DIM = (
    CAR05A   => [0.98, -2.46, 2.45, 1.45, 0.68, 0.85],
    CAR06A   => [1.19, -2.67, 2.45, 1.86, 0.85, 1.00],
    CAR07A   => [0.93, -2.40, 2.41, 1.79, 0.80, 0.80],
    CAR08A   => [1.01, -2.20, 2.20, 1.62, 0.68, 0.85],
    TRUCK01A => [1.51, -7.73, 5.98, 4.27, 1.10, 0.80],
);
# Projecteur avant : blanc chaud, portée 60 m, cône de 60 deg ; lumière arrière : rouge, 10 m, large.
my @PHARE = ('LightLayer=1', 'Radius=60', 'Intensity=60', 'InnerCone=30', 'OuterCone=60', 'CastShadows=0', 'Use Temperature=0', 'Color=1;0.95;0.85;1');
my @ARRIERE = ('LightLayer=1', 'Radius=12', 'Intensity=20', 'InnerCone=100', 'OuterCone=150', 'CastShadows=0', 'Use Temperature=0', 'Color=1;0.06;0.02;1');

sub run { system(@_) == 0 or die "echec : @_\n" }
sub plm { my ($cmd, $in, $out, @m) = @_; my $f = "$TMP/plm.args"; open(my $h, '>', $f) or die "$f: $!\n"; print $h map { "$_\n" } @m; close $h;
    system("perl tools/plm.pl $cmd '$in' '$out' '\@$f' | tail -1") == 0 or die "plm.pl $cmd a echoue\n"; unlink $f }
sub id { sprintf '%08x', unpack('N', md5("ghostrider/" . shift)) }
sub cm { my $v = shift; sprintf "%d", int(100 * $v + 0.5) }

# --- véhicules du circuit (position monde : PROPS ni décalé ni tourné, vérifié par placer.pl)
my $t = TT3::read_plm("$SRC/$TRK");
sub wpos { my ($p, $n) = @_; my @w = (0, 0, 0); for (; $n; $n = $n->{parent} ? $p->{byid}{ $n->{parent} } : undef) { $w[$_] += $n->{t}[$_] for 0 .. 2 } @w }
my @veh;
for my $n (@{ $t->{nodes} }) { next unless $n->{name} =~ /^Trafic_[AB]_\d+_\d+$/;
    my ($ty) = ($n->{psi} // '') =~ /AUTOROUTE_V_(\w+)\.PSI$/ or die "$n->{name} : type de vehicule inconnu\n";
    $DIM{$ty} or die "$ty : dimensions inconnues\n"; push @veh, { name => $n->{name}, w => [wpos($t, $n)], rot => [@{ $n->{t} }[3 .. 5]], ty => $ty } }
die "aucun vehicule Trafic_* dans $SRC/$TRK\n" unless @veh;
# position monde d'un point décalé dans le repère du véhicule (cap seul, comme trafic.dll)
sub decale { my ($v, $av, $h) = @_; my $a = $v->{rot}[2] * 3.14159265358979 / 180; ($v->{w}[0] + $av * sin($a), $v->{w}[1] - $av * cos($a), $v->{w}[2] + $h) }

# --- boîtes de collision, sous PitStop comme le sol et les murs de placer.pl
my $ps = $t->{byid}{ hex 'c66920d5' } or die "PitStop introuvable\n"; my @PS = wpos($t, $ps);
my (@add, @set);
for my $v (@veh) { my ($hw, $y0, $y1, $h) = @{ $DIM{ $v->{ty} } };
    my ($av, $ha) = (-($y0 + $y1) / 2, $h / 2 + 0.05); $av = 0 if $av < 0;       # centre de la boîte (avant >= 0 pour le nom)
    my $name = sprintf '%s_C%s_%s', $v->{name}, cm($av), cm($ha); my $id = id($name); my @p = decale($v, cm($av) / 100, cm($ha) / 100);
    push @add, sprintf('#bbdf45a3>#c66920d5:%s:%.3f,%.3f,%.3f:%.4f,%.4f,%.4f:%s', $name, map({ $p[$_] - $PS[$_] } 0 .. 2), @{ $v->{rot} }, $id);
    push @set, map { "#$id:$_" } sprintf('Size=%.4f;%.4f;%.4f', 2 * $hw - 0.1, $y1 - $y0 - 0.1, $h - 0.1),
        'Type=Kinematic', 'CollisionGroup=0', 'Physics Material=DATA:/PHYSICALMATERIAL/CCAMCBLOCKMETALFENCE.PMC', 'StartSleep=0' }
for my $n (@{ $t->{nodes} }) { push @set, "#" . sprintf('%08x', $n->{id}) . ":Visible=0" if $n->{name} =~ /^Trafic_[AB]_\d+_\d+_R$/ }
plm('add', "$SRC/$TRK", "$TMP/trk.1", @add); plm('set', "$TMP/trk.1", "$DST/$TRK", @set); unlink "$TMP/trk.1";
printf "boites de collision : %d\n", scalar @add;

# --- projecteurs et lumières arrière, dans le PLM principal (seul à avoir un projecteur à copier)
my $m = TT3::read_plm("$SRC/$MAIN");
my $lp = $m->{byid}{ hex 'd769ded9' } or die "Lighting_BikeStup introuvable\n"; my @L = wpos($m, $lp);
(@add, @set) = ();
for my $v (@veh) { my ($hw, $y0, $y1, $h, $zf, $zr) = @{ $DIM{ $v->{ty} } };
    for my $k (['P', -$y0 - 0.3, $zf, -82, \@PHARE], ['Q', $y1 - 0.2, $zr, 60, \@ARRIERE]) { my ($g, $d, $z, $rx, $props) = @$k;
        my $name = sprintf '%s_%s%s_%s', $v->{name}, $g, cm($d), cm($z); my $id = id($name);
        my @p = decale($v, ($g eq 'P' ? 1 : -1) * cm($d) / 100, cm($z) / 100);
        push @add, sprintf('#e47a71e0>#d769ded9:%s:%.3f,%.3f,%.3f:%d,0,%.4f:%s', $name, map({ $p[$_] - $L[$_] } 0 .. 2), $rx, $v->{rot}[2], $id);
        push @set, map { "#$id:$_" } @$props } }
plm('add', "$SRC/$MAIN", "$TMP/main.1", @add); plm('set', "$TMP/main.1", "$DST/$MAIN", @set); unlink "$TMP/main.1";
printf "lumieres des vehicules : %d\n", scalar @add;

# --- feux arrière intégrés à la texture ; verres de autoroute remis tels quels (masqués)
# v17 : feux_texture.pl n'est plus appelé (copies GHR05A / GHRTRK1A : carrosseries vertes en jeu)
# PACLOG du circuit repris de autoroute (bretelle.pl le complète)
run("mkdir -p '$DST/PACLOG/LEVELS/IOM_SNAEFELL/TRACK_CLYPSE_1' && cp '$SRC/PACLOG/Levels/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PACLOG' '$DST/PACLOG/LEVELS/IOM_SNAEFELL/TRACK_CLYPSE_1/'");
for my $f ((map { "GRAPH/ROADS/MESH/AUTOROUTE_R_$_.P3D" } sort keys %DIM), 'GRAPH/TRACKS/COMMON/PROPS/PMA/AUTOROUTE_FEU_RGE.PMA') {
    run("cp '$SRC/$f' '$DST/$f'") }

# --- départ sur la bretelle d'insertion de l'aire (sol, glissière ouverte, positions de départ)
(my $axe = $SRC) =~ s{/WIN32$}{/trace.txt};
run("perl -Itools ../ghostrider-tt3mods/sources/bretelle.pl '$axe' '$SRC' '$DST' '$TMP/bretelle'");
