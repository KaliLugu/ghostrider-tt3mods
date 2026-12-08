#!/usr/bin/perl
# Icône (256x256) et bannière (1280x320) du mod GhostRider : autoroute de nuit en perspective,
# lampadaires orangés, faisceau de phare. PNG écrits sans module externe (Compress::Zlib).
#   perl out/mods/ghostrider/sources/images.pl    -> out/mods/ghostrider/archive/icone.png, banniere.png
use strict; use warnings;
use Compress::Zlib qw(compress crc32);
use File::Basename qw(dirname);

my $dest = dirname(__FILE__) . '/../archive';

sub png {
    my ($f, $w, $h, $px) = @_;   # $px : chaîne RGB, ligne par ligne
    my $raw = join '', map { "\0" . substr($px, $_ * $w * 3, $w * 3) } 0 .. $h - 1;
    my $chunk = sub { my ($t, $d) = @_; pack('N', length $d) . $t . $d . pack('N', crc32($t . $d)) };
    open my $fh, '>:raw', $f or die "$f : $!\n";
    print $fh "\x89PNG\r\n\x1a\n", $chunk->('IHDR', pack('NNCCCCC', $w, $h, 8, 2, 0, 0, 0)),
        $chunk->('IDAT', compress($raw, 9)), $chunk->('IEND', '');
    close $fh;
    printf "%s : %dx%d, %d octets\n", $f, $w, $h, -s $f;
}

sub mix { my ($a, $b, $t) = @_; [map { $a->[$_] + ($b->[$_] - $a->[$_]) * $t } 0 .. 2] }

# Scène : point de fuite (vx, vy), demi-largeur de la route en bas de l'image.
sub scene {
    my ($w, $h, $vx, $vy, $demi, $phare_u) = @_;
    my @ciel_haut = (3, 5, 14); my @ciel_bas = (22, 30, 62);
    my @lampes;   # [x, y, rayon] des têtes de lampadaires
    for my $k (0 .. 13) {
        my $z = 1 + $k * 0.9;
        my $t = 1 / $z;
        my $y = $vy + $t * ($h - $vy);
        for my $cote (-1, 1) {
            my $x = $vx + $cote * 1.18 * $demi * $t;
            push @lampes, [$x, $y - 0.55 * $demi * $t, 1 + 0.06 * $demi * $t, $y, $t];
        }
    }
    my $px = '';
    for my $py (0 .. $h - 1) {
        for my $pxx (0 .. $w - 1) {
            my @c = (0, 0, 0);
            for my $sy (0.25, 0.75) { for my $sx (0.25, 0.75) {   # 4 échantillons par pixel
                my ($x, $y) = ($pxx + $sx, $py + $sy);
                my $col;
                if ($y < $vy) {
                    $col = mix(\@ciel_haut, \@ciel_bas, ($y / $vy) ** 2);
                    my $hs = (int($x * 0.7) * 73856093 ^ int($y * 0.7) * 19349663) % 1000;
                    $col = [200, 210, 255] if $hs < 2 && $y < $vy * 0.8;   # étoiles
                } else {
                    my $t = ($y - $vy) / ($h - $vy);
                    my $hw = $demi * $t;
                    $col = [6, 7, 10];
                    if ($hw > 0 && abs($x - $vx) < $hw * 1.04) {
                        my $u = ($x - $vx) / $hw;
                        my $z = 1 / ($t || 1e-6);
                        $col = [24, 25, 30];
                        my $au = abs $u;
                        if ($au > 1.0) { $col = [120, 120, 125] }                         # glissière
                        elsif ($au > 0.95) { $col = [200, 200, 190] }                     # ligne de rive
                        elsif ($au < 0.035) { $col = [90, 90, 95] }                       # terre-plein
                        elsif ((abs($au - 0.37) < 0.012 || abs($au - 0.66) < 0.012)
                               && ($z * 2.2 - int($z * 2.2)) < 0.45) { $col = [180, 180, 170] }   # pointillés
                        # faisceau du phare, sur la voie de droite
                        my $f = exp(-(($u - $phare_u) ** 2) / 0.03) * $t ** 1.5;
                        $col = [map { $col->[$_] + $f * (170, 185, 210)[$_] } 0 .. 2];
                    }
                }
                $c[$_] += $col->[$_] / 4 for 0 .. 2;
            } }
            # halos des lampadaires (additifs) et mâts
            my ($x, $y) = ($pxx + 0.5, $py + 0.5);
            for my $l (@lampes) {
                my ($lx, $ly, $r, $pied, $t) = @$l;
                my $d2 = (($x - $lx) ** 2 + ($y - $ly) ** 2) / ($r * $r);
                if ($d2 < 60) {
                    my $g = exp(-$d2 / 2) * 1.2 + exp(-$d2 / 18) * 0.35;
                    $c[0] += 255 * $g; $c[1] += 170 * $g; $c[2] += 70 * $g;
                }
                if (abs($x - $lx) < 0.5 + 0.004 * $demi * $t && $y > $ly && $y < $pied) {
                    @c = map { $_ * 0.3 + 40 } @c;
                }
                # lumière au sol sous chaque lampe
                my $sol = (($x - $lx) ** 2 / (4 * $r * $r) + ($y - $pied) ** 2 / ($r * $r)) ;
                if ($sol < 20 && $y > $vy) { my $g = exp(-$sol / 3) * 0.25; $c[0] += 120 * $g; $c[1] += 80 * $g; $c[2] += 30 * $g }
            }
            $px .= pack 'C3', map { $_ > 255 ? 255 : $_ < 0 ? 0 : int $_ } @c;
        }
    }
    return $px;
}

png("$dest/icone.png", 256, 256, scene(256, 256, 128, 104, 190, 0.55));
png("$dest/banniere.png", 1280, 320, scene(1280, 320, 520, 128, 900, 0.55));
