# syntax=docker/dockerfile:1
#
# Google Cloud Marketplace GKE BYOL deployer image for Mailwoman.
#
# Pulls the published OCI Helm chart (oci://ghcr.io/mailwoman/charts/mailwoman)
# at build time and packages it alongside schema.yaml into the official Google
# Cloud Marketplace Helm deployer base image. The resulting deployer embeds the
# chart offline so deployment into Private GKE clusters requires zero internet
# egress and zero ubbagent / Service Control metering sidecars.

ARG CHART_REGISTRY=oci://ghcr.io/mailwoman/charts/mailwoman
ARG CHART_VERSION=13.0.0
ARG DEPLOYER_BASE=gcr.io/cloud-marketplace-tools/k8s/deployer_helm:0.12.2

FROM alpine/helm:3.17.3 AS chart-fetch

ARG CHART_REGISTRY
ARG CHART_VERSION

WORKDIR /work
RUN helm pull "${CHART_REGISTRY}" --version "${CHART_VERSION}" --destination /work/chart

FROM ${DEPLOYER_BASE}

COPY --from=chart-fetch /work/chart/mailwoman-*.tgz /data/chart/mailwoman.tgz
COPY schema.yaml /data/schema.yaml

# Ensure the deployer runs without root privileges when permitted by the cluster.
USER 1000:1000
