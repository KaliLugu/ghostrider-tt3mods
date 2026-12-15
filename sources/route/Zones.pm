package Zones;
# Plan du décor de GhostRider (abscisses en m le long de l'axe), lu par construire.sh, placer.pl,
# formes.pl et bretelle.pl. Inspiré de un modèle 3D de référence : tout se règle ici.
use strict; use warnings;
our $NT = 20;                              # tronçons de SEG m (13 dans autoroute)
our $SEG = 12288 / 13; our $LONG = $SEG * $NT;
our $FIN = int($LONG) - 138;               # limite du trafic et du décor courant (12 150 dans autoroute)
our $ARRIVEE = 17900;                      # ligne d'arrivée
# tunnel : caisson en béton, voûte en roche, grotte bleue qui s'élargit, façade à deux ouvertures rondes
our ($TA, $TB) = (11560, 13130); our $TV = $TA + 170; our $SR = 12480; our $SW = $SR - 230;
our ($MUR, $TALUS) = (250, 600);           # hors du tunnel : murs de soutènement, puis remblai
our @PASSAGES = ([6600, 6780], [13820, 13940]);          # passages couverts éclairés en orange
our @VILLES = ([4900, 7300, 34], [8500, 9900, 16], [14150, 17800, 64]);   # début, fin, nombre d'immeubles
sub milieu { my $s = shift; my $i = int($s / $SEG); $i * $SEG + 30 + 60 * int(($s - $i * $SEG) / 60) }   # entre deux lampadaires
our @PONTS = map { milieu($_) } 14900, 16400, 17400;
our @PORTIQUES = map { milieu($_) } 4790, 6150, 7150, 8550, 9700, 10700, 14400, 15500, 16700;
our @ARCHES_BLEUES = ();                   # v19 : plus d'arches bleues en plein air, le bleu est réservé à la grotte du tunnel (modèle de référence)
our @ARCHES_BLANCHES = map { milieu(17640) + 60 * $_ } 0 .. 4;
sub couvert { my $s = shift; return 1 if $s > $TA - 8 && $s < $TB + 8; for (@PASSAGES) { return 1 if $s > $_->[0] - 4 && $s < $_->[1] + 4 } 0 }       # pas de lampadaire
sub rive_prise { my ($a, $b) = @_; $b //= $a; return 1 if $b > $TA - $MUR - 15 && $a < $TB + $MUR + 15;                                         # pas de haie ni de panneau
    for (@PASSAGES) { return 1 if $b > $_->[0] - 15 && $a < $_->[1] + 15 } for (@PONTS, @PORTIQUES, @ARCHES_BLEUES, @ARCHES_BLANCHES) { return 1 if abs($a - $_) < 8 && $a == $b } 0 }
sub lampe { my $s = shift; $s > $TB ? '1;0.62;0.28;1' : '1;0.85;0.6;1' }         # après le tunnel : sodium, comme la vidéo
1;
