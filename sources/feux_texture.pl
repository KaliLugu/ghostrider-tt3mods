#!/usr/bin/perl
# Feux arrière intégrés aux véhicules du trafic : les vrais feux dessinés sur la carrosserie
# (texture des voitures du jeu) brillent, au lieu des verres ajoutés par le mod autoroute.
# À lancer depuis la racine de tt3-decomp (appelé par trafic_plus.pl) :
#   perl ../ghostrider-tt3mods/sources/feux_texture.pl AUTOROUTE/WIN32 ARCHIVE/WIN32 TMP ECLAT
# Pour chaque matériau (CAR05A, commun aux quatre voitures ; TRUCK01A) :
#   - masque : triangles du modèle AUTOROUTE_V_<TYPE> à l'arrière (35 cm du bout), à hauteur
#     de feu, dessinés dans l'espace UV ; on y garde les pixels rouges vifs (pas les
#     clignotants orange, les feux de recul ni la carrosserie bordeaux du camion) ;
#   - copie du matériau (GHR05A.PMA, GHRTRK1A.PMA : mêmes longueurs de noms) avec
#     EmissiveRangeMax1 = ECLAT ; MasksRatios (0, 0, 1, 0) y désigne le bleu de la carte _M,
#     comme le vert (0, 1, 0, 0) sur le verre des lampadaires, qui brille : la carte _M copiée
#     n'a plus de bleu qu'aux feux arrière (sinon chromes et roues brilleraient aussi) ;
#   - couleur (_D) des feux avivée ; AUTOROUTE_V_<TYPE>.PSI repointés ; PACLOG du circuit complété.
use strict; use warnings; use Compress::Zlib;
my ($SRC, $DST, $TMP, $ECLAT) = @ARGV; die "usage: $0 AUTOROUTE/WIN32 ARCHIVE/WIN32 TMP ECLAT\n" unless defined $ECLAT;
mkdir $TMP;
my $JEU = 'out/WIN32'; my $PR = 'GRAPH/TRACKS/COMMON/PROPS'; my $PK = 'TT3/WIN32/PKG/CHUNK_0';
my $PL = 'PACLOG/Levels/IOM_SNAEFELL/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PACLOG';
# matériau d'origine, nouveau nom (même longueur), types qui l'utilisent, hauteur max des feux
my @GROUPES = (['CAR05A', 'GHR05A', [qw(CAR05A CAR06A CAR07A CAR08A)], 1.4], ['TRUCK01A', 'GHRTRK1A', ['TRUCK01A'], 1.8]);
my $N = 2048;

sub run { system(@_) == 0 or die "echec : @_\n" }
sub slurp { open(my $h, '<:raw', $_[0]) or die "$_[0]: $!\n"; local $/; my $d = <$h>; close $h; $d }
sub spew { open(my $h, '>:raw', $_[0]) or die "$_[0]: $!\n"; print $h $_[1]; close $h }
sub besoin { my $p = shift; return if -f "$JEU/$p"; (my $k = "WIN32/$p") =~ tr{/}{\\};
    run('perl', 'tools/pkgextract.pl', $_, 'out', '^' . quotemeta($k) . '$') for glob("$PK/*.PKG"); -f "$JEU/$p" or die "$p introuvable dans les PKG\n" }
# PNG RGB 8 bits écrit par tools/ptx.pl export (filtre 0) -> RGB brut
sub png_lire { my $d = slurp(shift); my ($p, $idat, $w, $h) = (8, '');
    while ($p + 8 <= length $d) { my ($n, $t) = unpack('N a4', substr($d, $p, 8)); my $c = substr($d, $p + 8, $n); $p += 12 + $n;
        if ($t eq 'IHDR') { ($w, $h, my $b, my $ct) = unpack('N N C C', $c); die "PNG RGB 8 bits attendu\n" unless $b == 8 && $ct == 2 } elsif ($t eq 'IDAT') { $idat .= $c } }
    my $raw = uncompress($idat); my $o = '';
    for my $y (0 .. $h - 1) { my $l = substr($raw, $y * (3 * $w + 1), 3 * $w + 1); die "filtre PNG non nul\n" if ord $l; $o .= substr($l, 1) } ($o, $w, $h) }
sub chunk { my ($t, $d) = @_; pack('N', length $d) . $t . $d . pack('N', crc32($t . $d)) }
sub png_ecrire { my ($f, $rgb, $w, $h) = @_; my $raw = join '', map { "\0" . substr($rgb, $_ * 3 * $w, 3 * $w) } 0 .. $h - 1;
    spew($f, "\x89PNG\r\n\x1a\n" . chunk('IHDR', pack('N N C5', $w, $h, 8, 2, 0, 0, 0)) . chunk('IDAT', compress($raw, 6)) . chunk('IEND', '')) }

my $paclog = slurp("$SRC/$PL"); my @ajouts;
for my $g (@GROUPES) { my ($orig, $nouv, $types, $zmax) = @$g;
    besoin("$PR/PMA/$orig.PMA"); besoin("$PR/TEXTURES/${orig}_$_.PTX") for qw(D M);
    my %img; for my $c (qw(D M)) { run("perl tools/ptx.pl export '$JEU/$PR/TEXTURES/${orig}_$c.PTX' '$TMP/${orig}_$c.png' >/dev/null");
        my ($d, $w, $h) = png_lire("$TMP/${orig}_$c.png"); die "${orig}_$c : $w x $h au lieu de $N\n" unless $w == $N && $h == $N; $img{$c} = $d }
    # zone de l'arrière dans l'espace UV, tous types du groupe
    my $zone = "\0" x ($N * $N / 8); my $tri = 0;
    for my $ty (@$types) { my $obj = "$TMP/v_$ty.obj"; run("perl tools/p3d2obj.pl '$SRC/GRAPH/ROADS/MESH/AUTOROUTE_V_$ty.P3D' '$obj' >/dev/null");
        my (@v, @t); open(my $f, '<', $obj) or die; my @l = <$f>; close $f;
        for (@l) { push @v, [$1, $2, $3] if /^v (\S+) (\S+) (\S+)/; push @t, [$1, $2] if /^vt (\S+) (\S+)/ }
        my $y1 = -9e9; $_->[1] > $y1 and $y1 = $_->[1] for @v;
        for (@l) { next unless /^f (\d+)\/(\d+) (\d+)\/(\d+) (\d+)\/(\d+)/; my @i = ($1, $3, $5); my @k = ($2, $4, $6);
            next if grep { $v[$_ - 1][1] < $y1 - 0.35 || $v[$_ - 1][2] < 0.3 || $v[$_ - 1][2] > $zmax } @i;
            # vt de p3d2obj : (u, 1 - v) ; ligne de l'image = v (répété : partie fractionnaire)
            my @p = map { my ($u, $w) = @{ $t[$_ - 1] }; [frac($u) * $N, frac(1 - $w) * $N] } @k;
            $tri++; remplir($zone, @p) } }
    # pixels rouges de la zone optique (bleu de _M) dans cette zone
    my ($nm, $nd) = ($img{M}, $img{D}); my $n = 0;
    for my $i (0 .. $N * $N - 1) { my $b = 3 * $i + 2; vec($nm, $b, 8) = 0 }       # plus d'éclat ailleurs
    for my $i (0 .. $N * $N - 1) { next unless vec($zone, $i, 1);
        my ($r, $gg, $bb) = unpack('C3', substr($img{D}, 3 * $i, 3));         
        next unless $r > 70 && $r > 2.0 * $gg && $r > 1.4 * $bb;
        vec($nm, 3 * $i + 2, 8) = 255; $n++;
        my $rr = $r * 1.3 + 40; substr($nd, 3 * $i, 3) = pack('C3', $rr > 255 ? 255 : $rr, $gg / 2, $bb / 2) }
    die "$orig : aucun pixel de feu arriere trouve ($tri triangles)\n" unless $n;
    printf "%s : %d triangles a l'arriere, %d pixels de feux arriere\n", $orig, $tri, $n;
    png_ecrire("$TMP/${nouv}_M.png", $nm, $N, $N); png_ecrire("$TMP/${nouv}_D.png", $nd, $N, $N);
    if ($ENV{FEUX_APERCU}) {                                                      # contrôle : zone en bleu, feux en vert
        my $a = $img{D}; for my $i (0 .. $N * $N - 1) { next unless vec($zone, $i, 1);
            substr($a, 3 * $i, 3) = vec($nm, 3 * $i + 2, 8) ? "\0\xff\0" : "\0\0\xff" }
        png_ecrire("$TMP/${nouv}_apercu.png", $a, $N, $N); next }
    mkdir "$DST/$PR/TEXTURES";
    run("perl tools/ptx.pl import '$JEU/$PR/TEXTURES/${orig}_$_.PTX' '$TMP/${nouv}_$_.png' '$DST/$PR/TEXTURES/${nouv}_$_.PTX' >/dev/null") for qw(D M);
    # matériau : noms remplacés (même longueur), un paramètre de plus
    my $m = slurp("$JEU/$PR/PMA/$orig.PMA");
    (my $nb = $m =~ s/\Q$orig\E(?=\0)/$nouv/) == 1 or die "$orig.PMA : nom introuvable\n";
    ($m =~ s{TEXTURES/\Q${orig}\E_([DM])\.PTX}{TEXTURES/${nouv}_$1.PTX}g) == 2 or die "$orig.PMA : textures introuvables\n";
    $m =~ s/(.{4})(\x0b\0\0\0MasksRatios)/pack('V', unpack('V', $1) + 1) . $2/se or die "$orig.PMA : parametres introuvables\n";
    $m =~ s/\xcd\xab\z/pack('V', 17) . 'EmissiveRangeMax1' . pack('V', 5) . pack('f<', $ECLAT) . "\xcd\xab"/e or die "$orig.PMA : fin inattendue\n";
    spew("$DST/$PR/PMA/$nouv.PMA", $m);
    for my $ty (@$types) { my $f = "GRAPH/ROADS/TARMAC_LARGE/AUTOROUTE_V_$ty.PSI"; my $p = slurp("$SRC/$f");
        ($p =~ s{PMA/\Q$orig\E\.PMA}{PMA/$nouv.PMA}g) >= 1 or die "$f : $orig.PMA introuvable\n"; spew("$DST/$f", $p) }
    push @ajouts, map { "DATA:/$PR/$_" } "TEXTURES/${nouv}_D.PTX", "TEXTURES/${nouv}_M.PTX", "PMA/$nouv.PMA" }
exit 0 if $ENV{FEUX_APERCU};
my @l = split /\r\n/, $paclog; my %vu = map { $_ => 1 } @l;
die "$PL : derniere ligne inattendue\n" unless $l[-1] =~ /TRACK_CLYPSE_1\.PLM$/;
splice(@l, -1, 0, grep { !$vu{$_}++ } @ajouts);
(my $pld = $PL) =~ s{^PACLOG/Levels/}{PACLOG/LEVELS/} if -d "$DST/PACLOG/LEVELS";   # casse de l'archive
spew("$DST/$pld", join('', map { "$_\r\n" } @l));
print "materiaux des feux : eclat $ECLAT, PACLOG complete\n";

# triangle (coordonnées pixel) -> bits de $_[0], par la boîte englobante et les fonctions d'arête
sub remplir { my ($p, $q, $r) = @_[1 .. 3];
    my ($x0, $x1) = (min($p->[0], $q->[0], $r->[0]), max($p->[0], $q->[0], $r->[0]));
    my ($y0, $y1) = (min($p->[1], $q->[1], $r->[1]), max($p->[1], $q->[1], $r->[1]));
    return if $x1 - $x0 > $N / 2 || $y1 - $y0 > $N / 2;                         # UV à cheval sur un bord : ignoré
    my $e = sub { my ($a, $b, $x, $y) = @_; ($b->[0] - $a->[0]) * ($y - $a->[1]) - ($b->[1] - $a->[1]) * ($x - $a->[0]) };
    my $aire = $e->($p, $q, $r->[0], $r->[1]);
    for my $y (int($y0) - 1 .. int($y1) + 1) { next if $y < 0 || $y >= $N;
        for my $x (int($x0) - 1 .. int($x1) + 1) { next if $x < 0 || $x >= $N; my ($cx, $cy) = ($x + 0.5, $y + 0.5);
            my @w = ($e->($q, $r, $cx, $cy), $e->($r, $p, $cx, $cy), $e->($p, $q, $cx, $cy));
            my $dans = abs($aire) < 1e-9 ? 0 : $aire > 0 ? !grep { $_ < -1 } @w : !grep { $_ > 1 } @w;   # marge d'un pixel
            vec($_[0], $y * $N + $x, 1) = 1 if $dans } } }
sub frac { my $x = shift; my $i = int($x); $i-- if $x < $i; $x - $i }
sub min { my $m = shift; $_ < $m and $m = $_ for @_; $m } sub max { my $m = shift; $_ > $m and $m = $_ for @_; $m }
