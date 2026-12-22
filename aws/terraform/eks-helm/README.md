# Mailwoman EKS Helm Terraform Module

Deploys the official Mailwoman OCI Helm chart (`oci://ghcr.io/mailwoman/charts/mailwoman`) onto Amazon EKS with Pod Security Standards (`restricted`), optional read-only Amazon EFS CSI `/data` mounting, and optional AWS Secrets Manager / External Secrets Operator integration for offline `mwl1` commercial license keys.

## Prerequisites

- An Amazon EKS cluster with configured Terraform `aws`, `kubernetes`, and `helm` providers.
- For geocoding with Amazon EFS: the AWS EFS CSI driver add-on (`aws-efs-csi-driver`) and an `efs-sc` StorageClass.
- For automated Secrets Manager sync: External Secrets Operator installed in the cluster (or supply a pre-created Kubernetes `Secret` via `license_key_k8s_secret_name`).

## Usage

```hcl
module "mailwoman_eks" {
  source = "git::https://github.com/mailwoman/cloud-deploy.git//aws/terraform/eks-helm?ref=main"

  release_name     = "mailwoman"
  namespace        = "mailwoman"
  chart_version    = "0.2.0"
  image_repository = "123456789012.dkr.ecr.us-east-1.amazonaws.com/mailwoman"
  image_tag        = "13.1.0-distroless"
  replica_count    = 2

  # Optional: read-only EFS CSI volume for /data/wof/candidate.db
  efs_file_system_id  = "fs-0123456789abcdef0"
  efs_access_point_id = "fsap-0123456789abcdef0"

  # Optional: External Secrets Operator IRSA role for AWS Secrets Manager
  license_key_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:mailwoman/license-AbCdEf"
  eks_oidc_provider_arn  = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
  eks_oidc_provider_url  = "oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
}
```

## External Secrets Operator Sync

When `license_key_secret_arn`, `eks_oidc_provider_arn`, and `eks_oidc_provider_url` are set, the module provisions a least-privilege IRSA role (`secretsmanager:GetSecretValue` scoped to the single secret ARN) and a bound Kubernetes `ServiceAccount`. Apply the `SecretStore` emitted by `output.external_secrets_secret_store_yaml` alongside an `ExternalSecret` targeting your secret name:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: mailwoman-license
  namespace: mailwoman
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: mailwoman-aws-secretsmanager
    kind: SecretStore
  target:
    name: mailwoman-license
    creationPolicy: Owner
  data:
    - secretKey: MAILWOMAN_LICENSE_KEY
      remoteRef:
        key: mailwoman/license
```

Mailwoman verifies the `mwl1` Ed25519 signature in-process with zero outbound network requests.

## Air-Gapped EKS Note

Mirror both the container image (`ghcr.io/sister-software/mailwoman`) and the OCI Helm chart (`oci://ghcr.io/mailwoman/charts/mailwoman`) into Amazon ECR, then override `chart_repository` and `image_repository` with your ECR URIs.
