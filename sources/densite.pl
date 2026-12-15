#!/usr/bin/perl
# Double le parc du trafic pour l'option `densite` (0 à 200 %) : chaque véhicule `Trafic_A|B_<s>_<voie>`
# reçoit une copie `Trafic_C|D_<s'>_<voie>` (C : sens de la course, D : sens inverse), avec ses feux
# (_F, _R), sa boîte (_C…) et ses lumières (_P…, _Q…). s' est à mi-chemin du véhicule suivant de la
# même voie et du même sens (aucune copie après le dernier). trafic.dll ne fait rouler les copies
# qu'au-delà de 100 %. Teinte de la copie tirée dans la palette de autoroute/placer.pl.
# À lancer depuis la racine de tt3-decomp, sur les PLM déjà construits (modifiés sur place) :
#   perl ../ghostrider-tt3mods/sources/densite.pl ../ghostrider-tt3mods/archive/fichiers/WIN32/LEVELS/IOM_SNAEFELL
use strict; use warnings; use Digest::MD5 qw(md5);
my $L = shift or die "usage: $0 DOSSIER/LEVELS/IOM_SNAEFELL\n";
my @PLM = ("$L/TRACK_CLYPSE_1/TRACK_CLYPSE_1.PLM", "$L/IOM_SNAEFELL.PLM");
my @COUL = ('0.6875;0.6875;0.6875;1', '0.1016;0.1016;0.1016;1', '0.0256;0.0571;0.1172;1', '0.2266;0.0336;0.0336;1',
            '0.0289;0.0938;0.0234;1', '0.8828;0.8828;0.8828;1', '0.30;0.30;0.32;1');
sub run { system(@_) == 0 or die "echec : @_\n" }

# entités du trafic de chaque PLM : (id, nom, parent, pos, rot), parent déduit de l'indentation
my (%ent, %veh);
for my $f (@PLM) {
    my @pile;
    for (`perl tools/plm.pl tree '$f'`) {
        my ($ind, $id, $nom) = /^(\s*)\[#(\w+)\] (\S+)/ or next;   # sans pos= pour certains parents
        my $d = length $ind; $#pile = $d - 1 if @pile > $d; $pile[$d] = $id;
        my ($sens, $s, $voie, $suite) = $nom =~ /^Trafic_([A-D])_(\d+)_(\d+)(.*)$/ or next;
        die "$f : $nom deja present, copies deja faites\n" if $sens eq 'C' || $sens eq 'D';
        my ($pos, $rot) = /pos=\(([^)]*)\)\s+rot=\(([^)]*)\)/ or die "$f : $nom sans position\n";
        my ($parent) = grep { defined } reverse @pile[0 .. $d - 1];
        push @{ $ent{$f} }, { id => $id, sens => $sens, s => $s, voie => $voie, suite => $suite, parent => $parent, pos => $pos, rot => $rot };
        $veh{"$sens $voie"}{$s} = 1 if $suite eq '' }
}
# s' de chaque véhicule : milieu avec le suivant de la même voie, dans le sens de marche
my %copie;
for my $k (keys %veh) {
    my ($sens) = split ' ', $k; my @s = sort { $a <=> $b } keys %{ $veh{$k} }; @s = reverse @s if $sens eq 'B';
    for my $i (0 .. $#s - 1) { $copie{"$k $s[$i]"} = int(($s[$i] + $s[$i + 1]) / 2) } }
srand(17); my %teinte;
my $n = 0;
for my $f (@PLM) {
    my (@add, @set);
    for my $e (@{ $ent{$f} }) {
        my $s2 = $copie{"$e->{sens} $e->{voie} $e->{s}"} // next;
        my $nom = sprintf 'Trafic_%s_%05d_%03d%s', $e->{sens} eq 'A' ? 'C' : 'D', $s2, $e->{voie}, $e->{suite};
        my $id = sprintf '%08x', unpack('N', md5("ghostrider/$nom"));
        push @add, sprintf('#%s>#%s:%s:%s:%s:%s', $e->{id}, $e->{parent}, $nom, $e->{pos}, $e->{rot}, $id);
        if ($e->{suite} eq '' && $f =~ /TRACK_CLYPSE_1/) {
            push @set, "#$id:Custom Vector4=" . ($teinte{$nom} //= $COUL[int rand @COUL]); $n++ } }
    next unless @add;
    s/ //g for @add;
    open(my $h, '>', "$f.ajouts") or die; print $h map { "$_\n" } @add; close $h;
    run('perl', 'tools/plm.pl', 'add', $f, "$f.tmp", "\@$f.ajouts");
    if (@set) { open($h, '>', "$f.modifs") or die; print $h map { "$_\n" } @set; close $h;
        run('perl', 'tools/plm.pl', 'set', "$f.tmp", "$f.tmp2", "\@$f.modifs"); rename "$f.tmp2", "$f.tmp" or die }
    rename "$f.tmp", $f or die; unlink "$f.ajouts", "$f.modifs";
    printf "%s : %d entites ajoutees\n", $f, scalar @add }
print "vehicules copies : $n\n";
