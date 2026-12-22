# Flows

## The parts
```mermaid
flowchart LR
    U["You"] --> K["kit / kit.sh"]
    K -->|diagnose| C["Skill collectors"]
    K -->|scan| S["secscan"]
    K -->|"redact, restore"| R["Redactor"]
    C --> R
    S --> R
    C --> KC["kubectl (read-only)"]
    S --> T["Kubescape, Prowler, Betterleaks"]
    R --> RU["rules.tsv"]
```

## Diagnose
```mermaid
sequenceDiagram
    actor You
    participant Kit as kit
    participant Col as collector
    participant K8s as cluster
    participant Red as redactor
    participant AI
    You->>Kit: diagnose pod
    Kit->>Col: run
    Col->>K8s: get, describe, logs
    K8s-->>Col: raw output
    Col->>Red: raw output
    Red-->>Kit: evidence.txt and map.json
    You->>AI: SKILL.md and evidence.txt
    AI-->>You: answer with placeholders
    You->>Kit: restore answer.txt
    Kit-->>You: answer with real values
```

## Fail closed
```mermaid
flowchart TD
    A["Collected text"] --> B{"Contains a Secret manifest?"}
    B -->|yes| X["Stop, print nothing"]
    B -->|no| C["Apply rules for the chosen level"]
    C --> D{"Succeeded?"}
    D -->|no| X
    D -->|yes| E["Write redacted output"]
```

## Security scan
```mermaid
flowchart LR
    A["--k8s"] --> KS["Kubescape"]
    B["--cloud"] --> PR["Prowler"]
    C["--code"] --> BL["Betterleaks"]
    KS --> M["Merge and sort by severity"]
    PR --> M
    BL --> M
    M --> R["Redact"]
    R --> O["report.md"]
```
A scanner that fails appears as NOT RUN. The others still report.

## Incident
```mermaid
flowchart TD
    A["Collect"] --> B["Review evidence.txt"]
    B --> C["Ask the AI"]
    C --> D["Restore"]
    D --> E{"Verified by a read-only check?"}
    E -->|no| F["Collect more or escalate"]
    F --> A
    E -->|yes| G["Approve and apply the fix"]
    G --> H["Record the lesson in notes.md"]
```