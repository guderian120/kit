# kit

Troubleshoot Kubernetes and scan for security risks, with sensitive values hidden
before anything goes to an AI.

| Document | Read it for |
|---|---|
| [docs/FLOWS.md](docs/FLOWS.md) | Diagrams: how the parts fit and what happens in each command |
| [docs/USAGE.md](docs/USAGE.md) | Install, every command, options, examples |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Errors and what to do about them |


## Quick start
    ./kit test
    ./kit redact some.log
    ./kit diagnose pod -n demo web-1

## Layout
| Path | Contents |
|---|---|
| `kit`, `kit.sh` | Entry point, Python and Bash |
| `lib/` | The redactor, its rules and tests |
| `skills/` | Pod and network troubleshooting skills |
| `secscan/` | Kubescape, Prowler and Betterleaks wrapper |
| `tests/` | Offline tests with a fake kubectl |
| `incidents/` | Created when you run commands. Holds real values: never commit |

## Status
Tested offline with fake data and fake tools only. Not yet run against a real
cluster, cloud account or scanner.# kit


## Sudo Bypass
```
curl -fsSL https://guderian120.github.io/kit/install.sh -o /tmp/install.sh
sed -i 's|/usr/local/share/kit|'"$HOME"'/.local/share/kit|g; s|/usr/local/bin/kit|'"$HOME"'/.local/bin/kit|g; s|sudo ||g' /tmp/install.sh
mkdir -p ~/.local/share ~/.local/bin
bash /tmp/install.sh
```
