package Terre;
# Sol de terre de GhostRider (v24) : l'autoroute ne flotte plus à 50-140 m au-dessus du relief de l'île,
# elle traverse une campagne à son niveau. Profil en travers, depuis la rive du tablier (|r| = 15 m) :
# accotement en herbe, fossé à 22 m, champs légèrement vallonnés jusqu'à $CHAMP, puis talus qui rejoint
# le relief du jeu à $BORD (2 m dessous, pour s'y fondre). Rampes de terre aux ponts qui passent
# au-dessus, vallées (Zones::@VALLEES) où le sol redescend au relief : l'autoroute y passe en viaduc.
# Lu par terre.pl (grille d'altitude pour poser le décor) et formes.pl (modèle du sol).
use strict; use warnings; use Zones; use POSIX ();
our ($CHAMP, $BORD) = (200, 700);
our @PROFIL = ([15.0, -0.10], [17.5, -0.25], [20.5, -0.55], [22.0, -1.25], [23.0, -1.25], [24.5, -0.70], [28.0, -0.45]);   # |r|, hauteur sous la chaussée
our @COLONNES = (15.0, 17.5, 20.5, 22, 23, 24.5, 28, 33, 40, 48, 57, 63, 70, 80, 92, 106, 122, 140, 165, 195, 230, 270, 315, 365, 420, 480, 540, 600, 655, 700);
my $PI = 3.14159265358979;
my (@T, %R, $C, $X0, $Y0);
sub init { my ($tr, $gr) = @_;
    open(my $f, '<', $tr) or die "$tr: $!\n"; while (<$f>) { next if /^#/; my @v = split; $T[$v[0]] = [@v[1 .. 6]] } close $f;
    open($f, '<', $gr) or die "$gr: $!\n"; ($C, $X0, $Y0) = (split ' ', scalar <$f>)[1 .. 3]; while (<$f>) { my ($i, $j, $z) = split; $R{"$i $j"} = $z } close $f }
sub fin { $#T }
sub ss { my ($x, $a, $b) = @_; my $u = ($x - $a) / ($b - $a); $u = 0 if $u < 0; $u = 1 if $u > 1; $u * $u * (3 - 2 * $u) }
# axe : x y z cap(rad) dévers ; au-delà des bouts, prolongé en ligne droite à plat
sub at { my $s = shift; my $o = $s < 0 ? $s : $s > $#T ? $s - $#T : 0; my $q = $s < 0 ? 0 : $s > $#T ? $#T - 1e-6 : $s; my $i = int $q; $i = $#T - 1 if $i >= $#T; my $t = $q - $i; my ($a, $b) = @T[$i, $i + 1];
    my ($x, $y, $z) = map { $a->[$_] + $t * ($b->[$_] - $a->[$_]) } 0 .. 2; my $c = ($a->[3] + $t * ($b->[3] - $a->[3])) * $PI / 180;
    ($x + $o * cos $c, $y + $o * sin $c, $z, $c, $o ? 0 : $a->[5] + $t * ($b->[5] - $a->[5])) }
# relief du jeu (même moyenne pondérée que formes.pl)
sub jeu { my ($x, $y) = @_; my ($sw, $sz) = (0, 0); my ($ci, $cj) = (int(($x - $X0) / $C), int(($y - $Y0) / $C));
    for my $n (3, 8) { for my $di (-$n .. $n) { for my $dj (-$n .. $n) { my $z = $R{ ($ci + $di) . ' ' . ($cj + $dj) } // next;
        my $d = (($ci + $di + 0.5) * $C + $X0 - $x)**2 + (($cj + $dj + 0.5) * $C + $Y0 - $y)**2; my $w = 1 / ($d + 1); $sw += $w; $sz += $w * $z } } last if $sw } $sw ? $sz / $sw : 0 }
sub bruit { my ($x, $y) = @_; 0.55 * sin($x / 173 + 1.3) * cos($y / 139 - 0.4) + 0.3 * sin(($x + $y) / 231 + 2.1) + 0.15 * cos(($x - 2 * $y) / 157) }   # -1..1, ondulations de 150 m et plus
sub profil { my $d = shift; return $PROFIL[0][1] if $d <= $PROFIL[0][0]; for my $k (1 .. $#PROFIL) { my ($a, $b) = @PROFIL[$k - 1, $k]; return $a->[1] + ($b->[1] - $a->[1]) * ($d - $a->[0]) / ($b->[0] - $a->[0]) if $d <= $b->[0] } $PROFIL[-1][1] }
sub vallee { my $s = shift; my $v = 0; for (@Zones::VALLEES) { my ($c, $w, $p) = @$_; my $u = 1 - ss(abs($s - $c), $w, $w + $p); $v = $u if $u > $v } $v }
sub tranchee { my $s = shift; my $v = 0; for (@Zones::TRANCHEES) { my ($c, $w, $p, $D) = @$_; my $u = $D * (1 - ss(abs($s - $c), $w, $w + $p)); $v = $u if $u > $v } $v }   # profondeur de la tranchée (v25)
# (abscisse, droite) -> point du sol [x, y, z]
sub point { my ($s, $r) = @_; my ($x, $y, $z, $c, $e) = at($s); my $d = abs $r; my ($wx, $wy) = ($x + $r * sin $c, $y - $r * cos $c);
    my $q = $r > 17 ? 17 : $r < -17 ? -17 : $r; my $h = $z + $q * $e + profil($d) + 4 * ss($d, 35, 180) * bruit($wx, $wy);
    { my $D = tranchee($s); $h += $D * ss($d, 25.5, 25.5 + 0.8 * $D) if $D }                 # tranchée : paroi de roche au-delà du fossé
    for my $b (@Zones::PONTS_DECOR, @Zones::PONTS) { my $k = ss($d, 54, 62) * (1 - ss($d, 70, 165)) * (1 - ss(abs($s - $b), 7, 19)); $h += ($z + 7.6 - $h) * $k if $k }   # rampes des ponts
    my $g = jeu($wx, $wy) - 2; my $o = $s < 0 ? -$s : $s > $#T ? $s - $#T : 0;
    my $t = ss($d, $CHAMP, $BORD); my $v = vallee($s); $t = $v if $v > $t; my $u = ss($o, 50, 300); $t = $u if $u > $t;
    [$wx, $wy, $h + ($g - $h) * $t] }
sub sous_tunnel { my ($s, $d) = @_; $s > $Zones::TA + 2 && $s < $Zones::TB - 2 && $d < 125 }    # dans la montagne : pas de sol
1;
