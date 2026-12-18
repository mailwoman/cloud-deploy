<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-1d40bc?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Blueprint de empacotamento para Google Cloud Marketplace (GKE BYOL)

Empacota o Mailwoman para o Google Cloud Marketplace Kubernetes Applications (GKE) em uma listagem **BYOL (Bring Your Own License)** usando tokens Ed25519 `mwl1` offline, com **zero SDK de medição** e **zero tráfego de rede de saída**.

## Arquitetura

- **Imagem da aplicação**: `ghcr.io/sister-software/mailwoman:13.0.0`, promovida por digest SHA-256 imutável para o repositório Artifact Registry do parceiro.
- **Imagem do deployer**: construída a partir de [`deployer/Dockerfile`](./deployer/Dockerfile), incorporando o chart Helm OCI (`oci://ghcr.io/mailwoman/charts/mailwoman`) e [`schema.yaml`](./schema.yaml).
- **Licenciamento**: gratuito sob AGPL-3.0-only por padrão, ou licença comercial BYOL por meio de um `Secret` existente no Kubernetes referenciado por `license.existingSecret`. Sem `ubbagent`, sem chamadas à Google Service Control API e sem telemetria.
- **Armazenamento**: inicia em modo somente análise por padrão (`/health` retorna `200`, `/parse` usa os pesos embutidos). Defina `gazetteer.enabled=true` e `gazetteer.existingClaim` para montar um PVC Filestore ou `ReadOnlyMany` somente leitura em `/data`.

## Etapa 1: promover a imagem da aplicação por digest para o Artifact Registry

Nunca reconstrua a imagem da aplicação para o GCP Marketplace; copie diretamente o digest multiarquitetura ou `linux/amd64` verificado para que a proveniência de SBOM e Cosign permaneça idêntica ao upstream:

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.0.0"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.0.0"

# Confirm digest parity and Container Analysis scan status
gcloud artifacts docker images describe \
  "${PARTNER_REGISTRY}/mailwoman@${DIGEST}" \
  --show-package-vulnerability
```

Confirme zero CVEs Critical/High corrigíveis no Artifact Analysis antes de prosseguir.

## Etapa 2: compilar e enviar a imagem do deployer do Marketplace

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## Etapa 3: verificar com `mpdev`

Execute a ferramenta de verificação do Google Cloud Marketplace (`mpdev`) em um cluster GKE de teste limpo com o Application CRD instalado:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

Para testar uma instalação completa com um segredo de licença BYOL `mwl1` offline:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Verifique a prontidão no modo somente análise dentro do cluster:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Etapa 4: envio no Partner Portal (portão do operador)

Após a aprovação em `mpdev verify` e a confirmação de imagens limpas pelo Artifact Analysis, envie no Google Cloud Producer Portal as referências fixadas por digest das imagens do deployer e da aplicação. Consulte [`manifest-annotations.md`](./manifest-annotations.md) para o mapeamento exato da anotação `com.googleapis.cloudmarketplace.product.service.name`.
