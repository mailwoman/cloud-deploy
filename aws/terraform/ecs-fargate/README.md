# Mailwoman ECS Fargate Terraform Module (AWS Service Catalog Ready)

Deploys the hardened Mailwoman HTTP and OGC API container (`ghcr.io/sister-software/mailwoman:13.1.0-distroless`, overridable for Amazon ECR) on Amazon ECS Fargate. Package this directory as a `.tar.gz` artifact to publish it directly as an AWS Service Catalog `TERRAFORM_OPEN_SOURCE` or `TERRAFORM_CLOUD` product.

## Security and Runtime Defaults

- **Parse-only default**: Boots cleanly with zero external gazetteer (`/health` returns `200`, `/parse` and `/parse/batch` serve bundled neural weights, `/geocode` returns `503` until a gazetteer is mounted).
- **Immutable root filesystem**: Runs as UID/GID `1000:1000` (`node`), drops `ALL` Linux capabilities, sets `readonlyRootFilesystem = true`, and mounts an ephemeral writable bind volume at `/tmp`.
- **Architecture selection**: Supports `X86_64` (default `linux/amd64`) and `ARM64` (AWS Graviton once an `arm64` manifest is published or mirrored to ECR).
- **Optional read-only EFS `/data`**: Set `efs_file_system_id` (and optionally `efs_access_point_id`) to mount a pre-populated Mailwoman gazetteer at `/data` with `readOnly = true`, TLS in transit (`ENABLED`), and IAM `ClientMount`-only authorization.
- **Optional offline `mwl1` commercial license**: Set `license_key_secret_arn` to inject `MAILWOMAN_LICENSE_KEY` from AWS Secrets Manager at task startup. The container verifies the Ed25519 signature locally with zero outbound calls.

## Usage

```hcl
module "mailwoman" {
  source = "git::https://github.com/mailwoman/cloud-deploy.git//aws/terraform/ecs-fargate?ref=main"

  name_prefix        = "mailwoman-prod"
  image_uri          = "123456789012.dkr.ecr.us-east-1.amazonaws.com/mailwoman@sha256:..."
  cpu_architecture   = "X86_64"
  vpc_id             = "vpc-0123456789abcdef0"
  private_subnet_ids = ["subnet-aaa", "subnet-bbb"]
  alb_subnet_ids     = ["subnet-ccc", "subnet-ddd"]

  # Optional: mount a read-only gazetteer volume from EFS
  efs_file_system_id  = "fs-0123456789abcdef0"
  efs_access_point_id = "fsap-0123456789abcdef0"

  # Optional: inject an offline mwl1 commercial license token
  license_key_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:mailwoman/license-AbCdEf"
}
```

## Zero-Egress Air-Gapped Deployment (VPC Endpoints Only)

Mailwoman makes zero outbound network calls at runtime. To deploy in isolated private subnets with no Internet Gateway and no NAT Gateway:

1. Mirror the verified `ghcr.io/sister-software/mailwoman` digest into a private Amazon ECR repository in your VPC region and set `image_uri` to the ECR digest URI.
2. Provision these VPC endpoints in your isolated VPC:
   - `com.amazonaws.<region>.ecr.api` (Interface)
   - `com.amazonaws.<region>.ecr.dkr` (Interface)
   - `com.amazonaws.<region>.s3` (Gateway — required for ECR image layers)
   - `com.amazonaws.<region>.logs` (Interface — CloudWatch Logs)
   - `com.amazonaws.<region>.secretsmanager` (Interface — only if `license_key_secret_arn` is set)
   - `com.amazonaws.<region>.kms` (Interface — only if CMK encryption is configured)
3. Allow inbound TCP `2049` on your EFS mount target security group from `output.task_security_group_id` when using EFS.
4. Keep `assign_public_ip = false` and `alb_internal = true`.

## AWS Service Catalog Packaging

```sh
tar -czf mailwoman-ecs-fargate.tar.gz -C aws/terraform/ecs-fargate main.tf variables.tf outputs.tf versions.tf
```

Upload the archive to an S3 bucket referenced by your AWS Service Catalog `TERRAFORM_OPEN_SOURCE` product version.
