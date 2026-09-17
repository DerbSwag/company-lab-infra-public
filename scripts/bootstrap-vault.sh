#!/usr/bin/env bash
# Bootstrap Vault: init/unseal (if needed), enable k8s auth, create fastapi role + secret.
# Run after deploying standalone Vault. Idempotent where possible.
# Usage: ./scripts/bootstrap-vault.sh
set -euo pipefail
NS=vault
POD=vault-0
KEYS_FILE="${HOME}/vault-init-keys.json"

kx() { kubectl exec -n "$NS" "$POD" -- "$@"; }

# 1. Init (only if not initialized) — saves unseal key + root token locally.
# Guard: never overwrite a non-empty keys file (prevents losing keys on re-run).
if kubectl exec -n "$NS" "$POD" -- vault status -format=json 2>/dev/null | grep -q '"initialized": *false' \
   || ! kubectl exec -n "$NS" "$POD" -- vault status 2>&1 | grep -q "Initialized"; then
  if [ -s "$KEYS_FILE" ]; then
    echo "!! $KEYS_FILE already exists and is non-empty but Vault seems uninitialized. Aborting to avoid key loss." >&2
    exit 1
  fi
  echo ">> Initializing Vault (5 key shares, threshold 3)..."
  kx vault operator init -key-shares=5 -key-threshold=3 -format=json > "$KEYS_FILE"
  chmod 600 "$KEYS_FILE"
  echo ">> Keys saved to $KEYS_FILE with mode 600 (KEEP SAFE / store in sealed-secrets)"
fi

# 2. Unseal if sealed (requires threshold of 3 keys)
if kx vault status 2>/dev/null | grep -q "Sealed.*true"; then
  echo ">> Unsealing (applying threshold of 3 keys)..."
  for i in 0 1 2; do
    K=$(python3 -c "import json;print(json.load(open('$KEYS_FILE'))['unseal_keys_b64'][$i])")
    kx vault operator unseal "$K" >/dev/null
  done
  echo ">> Vault unsealed successfully."
fi

# 3. Configure auth + secrets using secure root login
ROOT=$(python3 -c "import json;print(json.load(open('$KEYS_FILE'))['root_token'])")
FASTAPI_DB_PASS="${FASTAPI_DB_PASS:-$(openssl rand -base64 24)}"

# Authenticate inside pod via stdin to avoid exposing root token in process arguments
kx sh -c 'vault login -no-print -' <<< "$ROOT"

kx sh -c '
SA=/var/run/secrets/kubernetes.io/serviceaccount
vault auth enable kubernetes 2>/dev/null || true
vault secrets enable -path=secret -version=2 kv 2>/dev/null || true
# SECURITY: Enforce JWT issuer validation
vault write auth/kubernetes/config \
  kubernetes_host="https://$KUBERNETES_PORT_443_TCP_ADDR:443" \
  token_reviewer_jwt=@$SA/token \
  kubernetes_ca_cert=@$SA/ca.crt \
  disable_iss_validation=false
echo "path \"secret/data/fastapi/*\" { capabilities = [\"read\"] }" | vault policy write fastapi -
vault write auth/kubernetes/role/fastapi bound_service_account_names=fastapi-sa bound_service_account_namespaces=default policies=fastapi ttl=1h
'

# Store randomly generated/supplied database password
kx vault kv put secret/fastapi/db username=fastapi password="$FASTAPI_DB_PASS" >/dev/null

echo ">> Bootstrap complete. fastapi role + secret/fastapi/db created."
