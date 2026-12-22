# Troubleshooting

First run `./kit test`. If it fails, fix that before anything else.

| You see | Likely cause | Do this |
|---|---|---|
| `Permission denied` | Execute bit lost | `chmod +x kit kit.sh lib/*.sh lib/*.py secscan/* skills/*/scripts/* tests/bin/*` |
| `cannot read pod` or `cannot read service` | Wrong name, namespace, context or RBAC, or no kubectl | `kubectl config current-context`, then `kubectl get pod -n NS` |
| Python traceback ending `FileNotFoundError: 'kubectl'` | kubectl not on PATH | Install it or fix PATH |
| `refusing a Kubernetes Secret manifest` | Input contains `kind: Secret` | Remove the manifest from the input |
| `redaction failed, nothing printed` | The redactor stopped | Read the line above it |
| `NOT RUN` in report.md | Scanner missing, not logged in, or it failed | Read the terminal error and run that scanner by itself |
| `jq is required` | Using `kit.sh scan` without jq | Install jq or use `./kit` |
| `ran, 0 findings` for code | Nothing matched | Check the folder path. Git history is not scanned |
| Restore leaves placeholders | Wrong folder, or the AI altered the placeholder | Keep answer.txt beside its map.json |
| Restore says map.json not found | answer.txt is outside the incident folder | Move it in |
| Something sensitive was not hidden | Level too high, or no rule | Use `-l 1`, or add a rule |
| Useful detail was hidden | Level too aggressive | Use `-l 3`, only for output that stays internal |
| Skill cannot find the redactor | Folder was copied | Symlink it instead |

## Errors in evidence.txt
These can be expected:
- `previous terminated container not found`: the container has not restarted.
- Unknown resource type `httproute` or `gateway`: Gateway API is not installed.
- `coredns` ConfigMap not found: common on GKE.
- `forbidden`: your account lacks that read permission.

## Sensitive data already shared
Rotate the exposed credential first, then follow your incident process.

## Reporting a problem
Send the command, the error and your OS. Redact it first with `./kit redact`.