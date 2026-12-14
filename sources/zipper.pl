#!/usr/bin/perl
# zipper.pl DOSSIER SORTIE.zip : met le contenu de DOSSIER à la racine du zip (deflate), trié.
# Archive importable dans le modloader : perl sources/zipper.pl archive ghostrider-<version>.zip
use strict;
use warnings;
use File::Find;
use IO::Compress::Zip qw(zip $ZipError :zip_method);

my ($dir, $out) = @ARGV;
die "usage: $0 DOSSIER SORTIE.zip\n" unless $dir && $out;
$dir =~ s{/+$}{};
my @files;
find({ no_chdir => 1, wanted => sub { push @files, $File::Find::name if -f $_ } }, $dir);
@files = sort @files;
zip(\@files => $out, FilterName => sub { s{^\Q$dir\E/}{} }, Method => ZIP_CM_DEFLATE,
    Minimal => 1, Zip64 => 0)
  or die "zip : $ZipError\n";
print scalar(@files), " fichiers\n";
