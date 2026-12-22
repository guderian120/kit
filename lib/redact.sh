#!/usr/bin/env bash
# Redact secrets from text. Same options and rules.tsv as redact.py.
# Needs only bash and perl (core modules), for jump boxes without Python.
#
#   redact.sh [-l 1-4] [-m map.json] [file]     redact (stdin if no file)
#   redact.sh -u -m map.json [file]             restore original values
#
# Levels: 1 paranoid, 2 strict, 3 standard (default), 4 known keys only.
# The map file holds real secrets: keep it local.
set -euo pipefail

level=3 map="" undo=0
usage() { sed -n '2,10p' "$0" >&2; exit 64; }
while getopts "l:m:uh" opt; do
  case $opt in
    l) level=$OPTARG ;;
    m) map=$OPTARG ;;
    u) undo=1 ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[[ $level =~ ^[1-4]$ ]] || usage
[[ $undo == 0 || -n $map ]] || usage
[[ $# -eq 0 || -r $1 ]] || { echo "redact: cannot read $1" >&2; exit 66; }
rules="$(cd "$(dirname "$0")" && pwd)/rules.tsv"

# Perl does the matching because grep/sed cannot handle these patterns.
read -r -d '' prog <<'PERL' || true
use strict; use warnings; use JSON::PP;
my ($level, $map, $undo, $rules) = splice(@ARGV, 0, 4);
binmode STDIN; binmode STDOUT;
local $/; my $text = <STDIN> // "";
if ($undo) {
  open my $fh, '<:raw', $map or die "redact: $map: $!\n";
  my $m = JSON::PP->new->utf8->decode(scalar <$fh>);
  for (values %$m) { utf8::encode($_) }
  $text =~ s{(<[A-Z0-9_]+_[0-9]+>)}{$m->{$1} // $1}ge;
  print $text; exit 0;
}
if ($text =~ /\bkind["']?\s*:\s*["']?Secret\b/) {
  print STDERR "redact: refusing a Kubernetes Secret manifest\n"; exit 2;
}
my (%seen, %count, %out);
open my $fh, '<', $rules or die "redact: $rules: $!\n";
for my $line (split /\n/, scalar <$fh>) {
  next if $line =~ /^(#|\s*$)/;
  my ($lvl, $kind, $pat) = split /\t/, $line, 3;
  next if $lvl < $level;
  $text =~ s{$pat}{
    my $all = $&;
    my ($s, $n) = $#+ ? ($-[1] - $-[0], $+[1] - $-[1]) : (0, length $all);
    my $val = substr($all, $s, $n);
    $seen{$val} //= "<${kind}_" . ++$count{$kind} . ">";
    substr($all, $s, $n) = $seen{$val};
    $all
  }ge;
}
if ($map ne "") {
  for my $v (keys %seen) { my $u = $v; utf8::decode($u); $out{$seen{$v}} = $u }
  umask 077;
  open my $mh, '>:raw', $map or die "redact: $map: $!\n";
  chmod 0600, $map;
  print $mh JSON::PP->new->utf8->pretty->canonical->encode(\%out);
  close $mh or die "redact: $map: $!\n";
}
print $text;
PERL

if [[ $# -gt 0 ]]; then exec <"$1"; fi
exec perl -e "$prog" -- "$level" "$map" "$undo" "$rules"
