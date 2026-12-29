#!/usr/bin/env bash
# Set Hermes' default model to a local Ollama model.
#
# Hermes model selection lives in /opt/data/config.yaml on the hermes-data
# PVC — not in the Deployment or any env var — so this sets it in the running
# pod with `hermes config set`, backs up the previous config first, then
# restarts the gateway so it picks the new model up. Re-run after any
# `kubectl apply -f k8s/deployment.yaml` that recreates the pod, or to
# switch models.
#
# The Deployment's hostAliases map "ollama" to the mooncake host's address
# (100.0.0.5), where Ollama listens on 0.0.0.0:11434. No API key is needed.
#
# Usage:
#   k8s/set-ollama-model.sh
#   MODEL=qwen3.5:9b OLLAMA_NUM_CTX=262144 k8s/set-ollama-model.sh
set -euo pipefail

NAMESPACE="${NAMESPACE:-hermes}"
MODEL="${MODEL:-muse-glimmer-1.5:30b-128k}"
OLLAMA_HOSTNAME="${OLLAMA_HOSTNAME:-ollama}"
OLLAMA_PORT="${OLLAMA_PORT:-11434}"
OLLAMA_NUM_CTX="${OLLAMA_NUM_CTX:-131072}"

echo "==> Waiting for hermes-agent pod in namespace ${NAMESPACE}..."
kubectl -n "${NAMESPACE}" wait --for=condition=ready pod \
  -l app.kubernetes.io/name=hermes-agent --timeout=180s >/dev/null
POD="$(kubectl -n "${NAMESPACE}" get pod \
  -l app.kubernetes.io/name=hermes-agent \
  -o jsonpath='{.items[0].metadata.name}')"
echo "==> Using pod ${POD}"

BACKUP="/opt/data/config.yaml.bak-$(date +%Y%m%d-%H%M%S)-pre-ollama"
kubectl -n "${NAMESPACE}" exec "${POD}" -- cp /opt/data/config.yaml "${BACKUP}"
echo "==> Backed up previous config to ${BACKUP}"

# "ollama" is an alias for the generic OpenAI-compatible ("custom") provider,
# so the endpoint is Ollama's /v1 API. ollama_num_ctx pins the context sent
# to the server; 131072 matches the context the 30b-128k runner is loaded
# with, instead of letting Hermes auto-detect the model's full 1M window.
kubectl -n "${NAMESPACE}" exec "${POD}" -- hermes config set model.default "${MODEL}"
kubectl -n "${NAMESPACE}" exec "${POD}" -- hermes config set model.provider ollama
kubectl -n "${NAMESPACE}" exec "${POD}" -- hermes config set model.base_url \
  "http://${OLLAMA_HOSTNAME}:${OLLAMA_PORT}/v1"
kubectl -n "${NAMESPACE}" exec "${POD}" -- hermes config set model.ollama_num_ctx "${OLLAMA_NUM_CTX}"

echo "==> Restarting gateway to pick up the new model..."
kubectl -n "${NAMESPACE}" rollout restart deployment/hermes-agent
kubectl -n "${NAMESPACE}" rollout status deployment/hermes-agent --timeout=180s

echo "==> Current model config:"
kubectl -n "${NAMESPACE}" exec \
  "$(kubectl -n "${NAMESPACE}" get pod -l app.kubernetes.io/name=hermes-agent -o jsonpath='{.items[0].metadata.name}')" \
  -- sh -c 'hermes config get model.default; hermes config get model.provider; hermes config get model.base_url; hermes config get model.ollama_num_ctx'
