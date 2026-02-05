#!/bin/bash

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo ""
echo "=========================================="
echo "  CONFIGURAZIONE K3S PER OIDC"
echo "=========================================="
echo ""

# Verificare se siamo root
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}ERROR: Questo script deve essere eseguito come root (sudo)${NC}"
    exit 1
fi

# --- CONFIGURAZIONE MODIFICATA ---
# Usiamo l'endpoint raggiungibile dall'esterno del cluster per evitare il loop DNS
KEYCLOAK_ISSUER_URL="https://keycloak.keycloak.svc.cluster.local:8443/realms/stack4things"
OIDC_CLIENT_ID="kubernetes"
OIDC_USERNAME_CLAIM="preferred_username"
OIDC_GROUPS_CLAIM="groups"

# Certificate Authority (Assicurati che il path sorgente sia corretto)
CA_SOURCE_PATH="<absolute_path>/s4t_crossplane_deployment/stack4things-improved/keycloak-kestone-integration/certificate/ca.crt"
CA_DEST_PATH="/etc/rancher/k3s/keycloak-ca.crt"
# --------------------------------

# File di configurazione k3s
K3S_CONFIG_FILE="/etc/rancher/k3s/config.yaml"

echo "1. Gestione certificato e configurazione..."

# Creare directory e copiare certificato
mkdir -p /etc/rancher/k3s
if [ -f "$CA_SOURCE_PATH" ]; then
    cp "$CA_SOURCE_PATH" "$CA_DEST_PATH"
    echo -e "${GREEN}✔ Certificato CA copiato${NC}"
else
    echo -e "${RED}❌ ERROR: Certificato non trovato in $CA_SOURCE_PATH${NC}"
    exit 1
fi

# Sovrascrittura/Creazione config.yaml (più sicuro dell'append per evitare flag duplicati)
cat > "$K3S_CONFIG_FILE" << EOF
kube-apiserver-arg:
  - "oidc-issuer-url=$KEYCLOAK_ISSUER_URL"
  - "oidc-client-id=$OIDC_CLIENT_ID"
  - "oidc-username-claim=$OIDC_USERNAME_CLAIM"
  - "oidc-groups-claim=$OIDC_GROUPS_CLAIM"
  - "oidc-ca-file=$CA_DEST_PATH"
EOF
echo -e "${GREEN}✔ File $K3S_CONFIG_FILE aggiornato con oidc-ca-file${NC}"

echo "2. Riavviare k3s per applicare le modifiche..."
systemctl daemon-reload
systemctl restart k3s

echo "3. Attesa k3s ready..."
for i in {1..10}; do
    if kubectl get nodes &> /dev/null; then
        echo -e "${GREEN}✔ K3s risponde correttamente${NC}"
        break
    fi
    echo -n "."
    sleep 3
done

echo ""
echo "=========================================="
echo -e "${GREEN}✅ K3S CONFIGURATO PER OIDC!${NC}"
echo "=========================================="