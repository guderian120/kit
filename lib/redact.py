#!/usr/bin/env python3
"""Redact secrets from text, with reversible, consistent placeholders.

Usage:
  redact.py [-l 1-4] [-m map.json] [file]     redact (stdin if no file)
  redact.py -u -m map.json [file]             restore original values

Levels: 1 paranoid, 2 strict, 3 standard (default), 4 known keys only.
The map file holds the real secrets: keep it local, never share or commit it.
Refuses Kubernetes Secret manifests (exit 2): short base64 values slip past regex.
"""
import argparse, json, os, re, sys

RULES = os.path.join(os.path.dirname(os.path.realpath(__file__)), "rules.tsv")


def load_rules(level):
    """Return [(type, compiled_regex)] for every rule active at this level."""
    rules = []
    with open(RULES, encoding="utf-8") as fh:
        for line in fh:
            if line.strip() and not line.startswith("#"):
                lvl, kind, pattern = line.rstrip("\n").split("\t")
                if int(lvl) >= level:
                    rules.append((kind, re.compile(pattern, re.ASCII)))
    return rules


def redact(text, level):
    """Return (redacted_text, {placeholder: original})."""
    seen, counts = {}, {}

    for kind, rx in load_rules(level):
        def swap(m):
            group = 1 if rx.groups else 0
            value = m.group(group)
            if value not in seen:
                counts[kind] = counts.get(kind, 0) + 1
                seen[value] = f"<{kind}_{counts[kind]}>"
            start, end = (i - m.start() for i in m.span(group))
            return m.group()[:start] + seen[value] + m.group()[end:]

        text = rx.sub(swap, text)
    return text, {ph: value for value, ph in seen.items()}


def restore(text, mapping):
    """Put original values back into text."""
    return re.sub(r"<[A-Z0-9_]+_[0-9]+>", lambda m: mapping.get(m.group(), m.group()), text)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("-l", "--level", type=int, choices=[1, 2, 3, 4], default=3)
    ap.add_argument("-m", "--map", help="mapping file to write (or read with -u)")
    ap.add_argument("-u", "--unredact", action="store_true")
    ap.add_argument("file", nargs="?")
    args = ap.parse_args()
    if args.unredact and not args.map:
        ap.error("-u needs -m")

    stream = open(args.file, "rb") if args.file else sys.stdin.buffer
    text = stream.read().decode("utf-8", "surrogateescape")

    if args.unredact:
        with open(args.map, encoding="utf-8", errors="surrogateescape") as fh:
            out = restore(text, json.load(fh))
    else:
        if re.search(r"""\bkind["']?\s*:\s*["']?Secret\b""", text):
            print("redact: refusing a Kubernetes Secret manifest", file=sys.stderr)
            return 2
        out, mapping = redact(text, args.level)
        if args.map:
            fd = os.open(args.map, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            os.chmod(args.map, 0o600)
            with open(fd, "w", encoding="utf-8", errors="surrogateescape") as fh:
                json.dump(mapping, fh, indent=2, ensure_ascii=False)
    sys.stdout.buffer.write(out.encode("utf-8", "surrogateescape"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
