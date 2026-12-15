#!/usr/bin/perl
# Prolonge l'axe du mod autoroute : garde ses COUPE premiers mètres tels quels (au chiffre près) et
# génère la suite, jusqu'à LONG, vers le nord (le tracé d'origine finissait au bord du terrain, côte est).
#   perl prolonger.pl TRACE_ORIGINE.TXT TRACE_SORTIE.TXT RELIEF.OBJ LONG [GRAINE]
# Mêmes règles que tools/trace.pl (clothoïdes, pente <= 4 %, raccords 13 000 / 8 800 m, dévers lissé
# sur 200 m, terrain du jeu à moins de 125 m, 25 m de marge au-dessus du relief) et même format.
use strict; use warnings;
my ($SRC, $DST, $OBJ, $LONG, $G0) = @ARGV; die "usage: $0 ORIGINE SORTIE RELIEF.OBJ LONG [GRAINE]\n" unless $LONG; $G0 //= 1;
my $COUPE = 11000; my $PI = 3.14159265358979;
my ($CAPN, $BANDE) = (88 * $PI / 180, 34 * $PI / 180);       # cap moyen (nord) et écart permis
my $FINALE = 1500;                                            # fin presque droite (arrivée)
my (@lig, @P, @ent); open(my $f, '<', $SRC) or die "$SRC: $!\n";
while (<$f>) { if (/^#/) { push @ent, $_; next } my @v = split; next if $v[0] >= $COUPE; push @lig, $_; $P[$v[0]] = [@v[1 .. 8]] } close $f;
die "$SRC : axe trop court\n" unless @P == $COUPE;

my $C = 50; my (%h, %b); open($f, '<', $OBJ) or die "$OBJ: $!\n";
while (<$f>) { next unless /^v (\S+) (\S+) (\S+)/; next if $1 < 4500 || $1 > 11000 || $2 < -10000 || $2 > 3000;
    my $k = int($1 / $C) . ',' . int(($2 + 20000) / $C); $h{$k} = $3 if !defined $h{$k} || $3 > $h{$k}; $b{$k} = $3 if !defined $b{$k} || $3 < $b{$k} } close $f;
sub cases { my ($x, $y, $n, $t) = @_; my ($i, $j) = (int($x / $C), int(($y + 20000) / $C)); grep { defined } map { my $d = $_; map { $t->{ ($i + $d) . ',' . ($j + $_) } } -$n .. $n } -$n .. $n }
sub sol { my $m = 0; for (cases(@_, 1, \%h)) { $m = $_ if $_ > $m } $m }
sub fond { my $m; for (cases(@_, 1, \%b)) { $m = $_ if !defined $m || $_ < $m } $m // 0 }
sub devers { my $k = shift; my $a = abs $k; return 0 unless $a;
    my $e = $a <= 1 / 4000 ? 0.025 * $a * 4000 : do { my $t = ($a - 1 / 4000) / (1 / 900 - 1 / 4000); 0.025 + 0.045 * ($t > 1 ? 1 : $t) }; ($k > 0 ? 1 : -1) * $e }

my $der = $P[-1]; my ($cap0, $g0) = ($der->[3] * $PI / 180, $der->[4]); my $log;
G: for my $g ($G0 .. $G0 + 4000) { srand($g); my @el = ([150, 0, 0, 'droite']); my ($s, $cap, $rp, $lt) = ($COUPE + 150, $cap0, undef, 500);
    while ($s < $LONG + 100) { my ($ra, $rb) = (1000, 2000); my $fin = $s > $LONG - $FINALE;
        if ($rp && $lt < 500) { $ra = $rp / 1.5 if $rp / 1.5 > $ra; $rb = $rp * 1.5 if $rp * 1.5 < $rb }
        my $R = exp(log($ra) + rand() * log($rb / $ra)); my $dev = ($cap - $CAPN) / $BANDE;
        my $sens = @el == 1 ? 1 : rand() * 2 - 1 > $dev ? 1 : -1; my $D = (14 + rand() * 34) * $PI / 180; $D = (40 + rand() * 25) * $PI / 180 if @el == 1;
        if (@el > 1) { my $max = $BANDE - $sens * ($cap - $CAPN); $D = $max if $D > $max; $D = 8 * $PI / 180 if $D < 8 * $PI / 180 }
        if ($fin) { push @el, [$LONG + 200 - $s, 0, 0, 'droite']; last }
        my $lm = 0.0702 * 130**3 / $R; my $A = sqrt($R * $lm); $A = $R / 3 if $A < $R / 3; my $Lc = $A * $A / $R; my $La = $R * $D - $Lc; if ($La < 0) { $Lc = $R * $D; $La = 0 }
        my $k = $sens / $R; $lt = 150 + rand() * 600; $rp = $R; $cap += $sens * $D; $s += 2 * $Lc + $La + $lt;
        push @el, [$Lc, 0, $k, 'clothoide'], [$La, $k, $k, 'arc'], [$Lc, $k, 0, 'clothoide'], [$lt, 0, 0, 'droite'] }
    my @q; my ($x, $y, $c) = (@$der[0, 1], $cap0); my @kk; $x += cos($c); $y += sin($c);
    for my $e (@el) { my ($L, $k0, $k1) = @$e; my $n = int($L + 0.5) or next;
        for my $i (0 .. $n - 1) { my $k = $k0 + ($k1 - $k0) * ($i + 0.5) / $n; push @q, [$x, $y, $c, $k]; my $d = $L / $n; $c += $k * $d; $x += cos($c - $k * $d / 2) * $d; $y += sin($c - $k * $d / 2) * $d } }
    my $N = $LONG - $COUPE; next if @q < $N + 1; $#q = $N;
    for (my $i = 0; $i <= $N; $i += 10) { next G unless cases(@{ $q[$i] }[0, 1], 2, \%h) }        # hors du terrain : refusé
    # profil en long
    my (@z, @gp); my $zz = $der->[2]; my $lim = 235;
    for (my $sv = 0; $sv <= $N; ) { my $Lg = 500 + rand() * 900; my $so = 0; for (my $i = $sv; $i < $sv + $Lg + 300 && $i <= $N; $i += 25) { my $v = sol(@{ $q[$i] }[0, 1]); $so = $v if $v > $so }
        my $ci = $so + 35 + rand() * 25; $ci = $lim if $ci > $lim; my $p = ($ci - $zz) / $Lg; $p = 0.04 if $p > 0.04; $p = -0.04 if $p < -0.04; push @gp, [$sv, $p]; $zz += $p * $Lg; $sv += $Lg }
    my ($gi, $gc) = (0, $g0); $zz = $der->[2] + $g0;
    for my $i (0 .. $N) { $gi++ while $gi + 1 < @gp && $i >= $gp[$gi + 1][0]; my $v = $gp[$gi][1]; $z[$i] = $zz;
        my $d = 1 / ($v > $gc ? 8800 : 13000); $gc = $v > $gc ? ($gc + $d > $v ? $v : $gc + $d) : ($gc - $d < $v ? $v : $gc - $d); $zz += $gc }
    my ($m, $za, $zb) = (9e9, 9e9, 0); for my $i (0 .. $N) { my $e = $z[$i] - sol(@{ $q[$i] }[0, 1]); $m = $e if $e < $m; $za = $z[$i] if $z[$i] < $za; $zb = $z[$i] if $z[$i] > $zb }
    next if $m < 25 || $zb > 260;
    my @K = ((map { $_->[6] } @P), map { $_->[3] } @q); my @dr = map { devers($_) } @K; my @cu = (0); push @cu, $cu[-1] + $_ for @dr;
    open(my $o, '>', $DST) or die "$DST: $!\n"; $log = sprintf "prolongation graine %d : %d a %d m, altitude %.0f a %.0f m, marge %.0f m au-dessus du relief", $g, $COUPE, $LONG, $za, $zb, $m;
    my $n = 0; for (@ent) { next if /^#\s+(\d+) m/ && $1 > $COUPE; print $o $_ unless /^# s x y z/; }
    my $sa = $COUPE; print $o "# prolonger.pl : $log\n"; for (@el) { my ($L, $k0, $k1, $t) = @$_; last if $sa > $LONG;
        printf $o "# %7.0f m  %-9s %6.0f m  %s\n", $sa, $t, $L, $t eq 'arc' ? sprintf('R = %.0f m %s', 1 / abs($k0), $k0 > 0 ? 'gauche' : 'droite') : ''; $sa += $L }
    print $o "# s x y z cap pente devers courbure sol\n", @lig;
    for my $i (0 .. $N) { my $s = $COUPE + $i; my ($a, $b) = ($s - 100, $s + 100); $b = $#dr if $b > $#dr; my $p = $i < $N ? $z[$i + 1] - $z[$i] : $z[$i] - $z[$i - 1];
        printf $o "%d %.3f %.3f %.3f %.4f %.5f %.5f %.7f %.2f\n", $s, @{ $q[$i] }[0, 1], $z[$i], $q[$i][2] * 180 / $PI, $p, ($cu[$b + 1] - $cu[$a]) / ($b - $a + 1), $q[$i][3], fond(@{ $q[$i] }[0, 1]) }
    close $o; print "$log\n"; exit 0 }
die "aucun prolongement valide\n";
