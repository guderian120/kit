# AKS
- Pull from ACR fails: `az aks check-acr -g RG -n CLUSTER --acr NAME.azurecr.io` (runs a test pod: ask first).
- Auth errors to Azure services: check Workload Identity labels, annotation and federated credential.
- Pending: check node pool autoscaler limits, VM quota, and subnet IPs for Azure CNI.
