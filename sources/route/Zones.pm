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
our @PONTS_DECOR = (5600, 9100);           # ponts simples de construire.sh (dalle et piles)
# v24 : sol de terre (Terre.pm). Vallées : [centre, demi-largeur du fond, longueur des pentes] ; le sol y
# redescend au relief du jeu et l'autoroute passe en viaduc. Ni ville, ni pont, ni portique dedans.
our @VALLEES = ([10300, 140, 160]);
# v25 : campagne (formes.pl). Hameaux : [abscisse, côté (-1 gauche, 1 droite), distance à l'axe, maisons] ;
# fermes isolées tirées au hasard ($FERMES) ; éoliennes : [première, côté, distance, nombre, pas] ;
# haies bocagères tous les 180 à 440 m de chaque côté, depuis $HAIES_DE.
our @HAMEAUX = ([4600, 1, 330, 5], [5900, -1, 420, 4], [7000, 1, 380, 6], [8000, -1, 300, 4], [9400, 1, 450, 5], [10300, -1, 280, 6],
                [10800, 1, 350, 3], [13950, -1, 330, 5], [14700, 1, 480, 4], [15800, -1, 400, 6], [16900, 1, 330, 4], [18300, -1, 350, 5]);
our $FERMES = 18;
our @EOLIENNES = ([5150, 1, 250, 5, 260], [8950, -1, 265, 5, 250], [14250, 1, 255, 4, 280], [16150, -1, 270, 5, 250]);
our $HAIES_DE = 4300;
# v26 : tranchées [centre, demi-longueur du fond, longueur des pentes, profondeur] : parois de roche au-delà du fossé
our @TRANCHEES = ([4640, 110, 90, 12], [13910, 120, 90, 14], [18350, 180, 100, 10]);
# routes secondaires : [pont, côté] ; la route descend la rampe du pont et finit dans un hameau à 255 m de l'axe
our @ROUTES = ([5600, 1], [5600, -1], [9100, -1], [$PONTS[1], 1], [$PONTS[2], -1]);
our @LIGNE_HT = ([4500, 180], [6950, 185], [7200, -185], [9950, -180], [10600, -200], [11000, -420]);   # [abscisse, distance] : pylônes tous les 300 m environ
our @STATION = (3700, 4060);               # station-service du sens inverse, à droite, en face de l'aire
our @CHANTIER = (9450, 9750);              # chantier de nuit sur l'accotement du sens inverse
our @CHATEAU = (15200, -1, 300);           # château éclairé : abscisse, côté, distance
our $BOSQUETS = 160; our $CLOTURE_DE = 3000;
our @PORTIQUES = map { milieu($_) } 4790, 6150, 7150, 8550, 9700, 10700, 14400, 15500, 16700;
our @ARCHES_BLEUES = ();                   # v19 : plus d'arches bleues en plein air, le bleu est réservé à la grotte du tunnel (modèle de référence)
our @ARCHES_BLANCHES = map { milieu(17640) + 60 * $_ } 0 .. 4;
sub couvert { my $s = shift; return 1 if $s > $TA - 8 && $s < $TB + 8; for (@PASSAGES) { return 1 if $s > $_->[0] - 4 && $s < $_->[1] + 4 } 0 }       # pas de lampadaire
sub rive_prise { my ($a, $b) = @_; $b //= $a; return 1 if $b > $TA - $MUR - 15 && $a < $TB + $MUR + 15;                                         # pas de haie ni de panneau
    for (@PASSAGES) { return 1 if $b > $_->[0] - 15 && $a < $_->[1] + 15 } for (@PONTS, @PORTIQUES, @ARCHES_BLEUES, @ARCHES_BLANCHES) { return 1 if abs($a - $_) < 8 && $a == $b } 0 }
sub lampe { my $s = shift; $s > $TB ? '1;0.62;0.28;1' : '1;0.85;0.6;1' }         # après le tunnel : sodium, comme la vidéo
1;
