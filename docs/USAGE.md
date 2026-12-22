# Usage

## Requirements
| Feature | Needs |
|---|---|
| `kit` | python3 |
| `kit.sh` | bash, perl |
| `diagnose` | kubectl with read access |
| `scan --k8s` | kubescape |
| `scan --cloud` | prowler, plus a read-only cloud login (`az login` for Azure) |
| `scan --code` | betterleaks |
| `scan` with `kit.sh` | also jq |

Install tools from their official instructions and pin versions.
Both entry points take the same commands. Examples use `./kit`.

## Commands
| Command | Output |
|---|---|
| `diagnose pod -n NS [-l N] POD` | evidence.txt |
| `diagnose net -n NS [-l N] SERVICE` | evidence.txt |
| `scan [--k8s] [--cloud C]... [--code DIR] [-l N]` | report.md |
| `redact [-l N] FILE` | evidence.txt |
| `restore FOLDER/answer.txt` | printed to screen |
| `test` | pass or fail |

Options go before the pod or service name. Each run except `restore` and `test`
creates a folder under `incidents/` (or `$KIT_HOME`) and prints the file path.

## Redaction levels (default 2)
| Level | Hides |
|---|---|
| 1 | Level 2 plus hostnames, cloud IDs, paths, node and namespace names |
| 2 | Level 3 plus IPs and emails |
| 3 | Level 4 plus passwords, bearer tokens, random-looking strings |
| 4 | Known key formats and private keys only |

Use 1 when output leaves your organisation. No level catches everything.

## Examples
    ./kit diagnose pod -n payments -l 1 api-7d9f
    ./kit diagnose net -n payments api
    ./kit scan --cloud aws --cloud azure
    ./kit scan --code ./app
    ./kit redact app.log

## Incident folder
| File | Purpose | Share? |
|---|---|---|
| evidence.txt / report.md | Redacted output | After you read it |
| map.json | Real values | Never |
| answer.txt | You save the AI reply here | It has placeholders only |
| notes.md | Your record | Check before sharing |

## Claude Code
    ln -s "$PWD/skills/k8s-pod-troubleshooting" ~/.claude/skills/
    ln -s "$PWD/skills/k8s-network-troubleshooting" ~/.claude/skills/

Link, do not copy: the skills use `lib/`. An assistant with a terminal can bypass
the redactor, so restrict its permissions or use the copy and paste route.

## Add a redaction rule
Add a tab-separated line to `lib/rules.tsv` (level, type, regex), add a case to
`lib/test.sh`, then run `./kit test`.