#!/usr/bin/perl
# Grille d'altitude du décor (format de tools/relief.pl) avec le sol de terre de Terre.pm à la place du
# relief du jeu le long de l'autoroute : bâtiments, piles et lumières posés au sol (--sol, --jusquau-sol,
# sol() de formes.pl) tombent sur les champs et non plus 100 m plus bas. Appelé par construire.sh :
#   perl -I ROUTE terre.pl TRACE.TXT RELIEF_JEU.TXT RELIEF_SORTIE.TXT
# Chaque case reçoit la moyenne des points du sol qui y tombent (échantillons tous les 5 m x 10 m).
use strict; use warnings; use Terre;
my ($TR, $GJ, $GS) = @ARGV; die "usage: $0 TRACE RELIEF_JEU RELIEF_SORTIE\n" unless $GS;
Terre::init($TR, $GJ);
open(my $f, '<', $GJ) or die "$GJ: $!\n"; my $h = <$f>; my ($C, $x0, $y0) = (split ' ', $h)[1 .. 3]; my %R; while (<$f>) { my ($i, $j, $z) = split; $R{"$i $j"} = $z } close $f;
my (%s, %n);
for (my $s = -300; $s <= Terre::fin() + 300; $s += 5) {
    for (my $d = 15; $d <= $Terre::BORD - 10; $d += 10) { for my $r (-$d, $d) { my $p = Terre::point($s, $r); my $k = int(($p->[0] - $x0) / $C) . ' ' . int(($p->[1] - $y0) / $C); $s{$k} += $p->[2]; $n{$k}++ } } }
$R{$_} = $s{$_} / $n{$_} for keys %s;
open(my $o, '>', $GS) or die "$GS: $!\n"; print $o $h; print $o "$_ ", sprintf("%.2f", $R{$_}), "\n" for sort keys %R; close $o;
printf "terre : %d cases du relief remplacees par le sol de l'autoroute\n", scalar keys %s;
