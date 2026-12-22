# GCP Marketplace Manifest Annotations (GKE BYOL)

Google Cloud Marketplace validates Kubernetes application manifests with `mpdev verify` before allowing a partner release into Artifact Registry. Because Mailwoman ships as a sovereign BYOL listing using offline Ed25519 `mwl1` tokens, the application deliberately omits `ubbagent` and Service Control reporting secrets while still carrying all required Marketplace discovery and Application CRD annotations.

## Required `Application` CRD Metadata

Every Helm render produced by the Marketplace deployer must emit one `app.k8s.io/v1beta1` `Application` resource in the target namespace with the partner service identifier:

```yaml
apiVersion: app.k8s.io/v1beta1
kind: Application
metadata:
  name: "{{ .Release.Name }}"
  namespace: "{{ .Release.Namespace }}"
  labels:
    app.kubernetes.io/name: "{{ .Release.Name }}"
    app.kubernetes.io/component: mailwoman
    app.kubernetes.io/part-of: mailwoman
  annotations:
    com.googleapis.cloudmarketplace.product.service.name: "services/mailwoman-byol.endpoints.sister-software-public.cloud.goog"
spec:
  descriptor:
    type: Mailwoman
    version: "13.1.0"
    description: >-
      Offline postal-address parsing and geocoding API with bundled neural
      weights and optional read-only /data gazetteer mount.
    maintainers:
      - name: Sister Software
        url: https://mailwoman.post
    links:
      - description: Documentation
        url: https://mailwoman.post/docs
  selector:
    matchLabels:
      app.kubernetes.io/name: "{{ .Release.Name }}"
  componentKinds:
    - group: apps
      kind: Deployment
    - group: ""
      kind: Service
    - group: ""
      kind: ServiceAccount
```

Replace `services/mailwoman-byol.endpoints.sister-software-public.cloud.goog` with the exact Service Management service name assigned in Google Cloud Partner Portal when registering the BYOL offer.

## Workload Security and Zero-Egress Annotations

Apply the following pod template settings in the Helm chart values (enforced by default in the Mailwoman chart):

- `runAsNonRoot: true`, `runAsUser: 65532`, `runAsGroup: 65532`
- `readOnlyRootFilesystem: true` with an `emptyDir` volume mounted at `/tmp`
- `allowPrivilegeEscalation: false` and `capabilities.drop: ["ALL"]`
- `seccompProfile.type: RuntimeDefault`
- Optional `NetworkPolicy` denying all egress except cluster DNS (if required by sidecars) — Mailwoman itself makes zero outbound DNS or TCP connections at runtime.

## Why No `ubbagent` or `reportingSecret`

- GCP Marketplace BYOL (Bring Your Own License) listings do not report usage metrics to Google Service Control.
- Including a `reportingSecret` property in `schema.yaml` or a `ubbagent` container breaks air-gapped Private GKE deployments by requiring outbound connectivity to `servicecontrol.googleapis.com`.
- Commercial entitlements are verified purely in-process from `MAILWOMAN_LICENSE_KEY` (`mwl1.<payload>.<signature>`) against Mailwoman's embedded Ed25519 trust register.
