#!/usr/bin/env bash
# Redact secrets from text. Same options and rules.tsv as redact.py.
# Needs only bash and perl (no modules), for jump boxes without Python.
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
# No "use" lines on purpose: minimal installs ship Perl without many modules.
# The map is a flat JSON object of strings, so it is read and written by hand.
my %esc = (n => "\n", r => "\r", t => "\t", b => "\b", f => "\f");
sub unesc {
  my $s = shift;
  $s =~ s{\\(?:u([0-9a-fA-F]{4})|(.))}{
    my ($hex, $c) = ($1, $2);
    if (defined $hex) { my $u = chr hex $hex; utf8::encode($u); $u }
    else { $esc{$c} // $c }
  }ge;
  $s
}
sub quote {
  my $s = shift;
  $s =~ s/([\\"])/\\$1/g;
  $s =~ s/([\x00-\x1f])/sprintf("\\u%04x", ord $1)/ge;
  "\"$s\""
}
my ($level, $map, $undo, $rules) = splice(@ARGV, 0, 4);
binmode STDIN; binmode STDOUT;
local $/; my $text = <STDIN> // "";
if ($undo) {
  open my $fh, '<:raw', $map or die "redact: $map: $!\n";
  my $json = <$fh> // "";
  my %m;
  while ($json =~ /"((?:[^"\\]++|\\.)*+)"\s*:\s*"((?:[^"\\]++|\\.)*+)"/g) {
    my ($k, $v) = ($1, $2);
    $m{unesc($k)} = unesc($v);
  }
  $text =~ s{(<[A-Z0-9_]+_[0-9]+>)}{$m{$1} // $1}ge;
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
  for my $v (keys %seen) { $out{$seen{$v}} = $v }
  umask 077;
  open my $mh, '>:raw', $map or die "redact: $map: $!\n";
  chmod 0600, $map;
  print $mh "{\n", join(",\n", map { "  " . quote($_) . ": " . quote($out{$_}) } sort keys %out), "\n}\n";
  close $mh or die "redact: $map: $!\n";
}
print $text;
PERL

if [[ $# -gt 0 ]]; then exec <"$1"; fi
exec perl -e "$prog" -- "$level" "$map" "$undo" "$rules"
