# EKS
- Pull from ECR fails: check node IAM role ECR read permissions, repo policy, network route to ECR.
- AccessDenied from the app: check EKS Pod Identity association or IRSA service account annotation.
- Pod stuck creating, IP errors: check VPC CNI (aws-node) logs and free subnet IPs.
