#!/bin/bash
set -e

echo "=== Setting up Loki (Logging) ==="

# Colors for output
GREEN='\033[0;32m'
NC='\033[0m' # No Color

# Check if helm is installed
if ! command -v helm &> /dev/null; then
    echo "Helm not found. Please install helm first."
    exit 1
fi

echo -e "${GREEN}Adding Grafana Helm repo...${NC}"
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

echo -e "${GREEN}Installing Loki Stack...${NC}"
# We disable Grafana in loki-stack because we already have it from kube-prometheus-stack
helm upgrade --install loki grafana/loki-stack \
  --namespace monitoring \
  --set grafana.enabled=false \
  --set promtail.enabled=true \
  --set loki.persistence.enabled=false

echo -e "${GREEN}Configuring Grafana Datasource for Loki...${NC}"
# Create a valid Secret that the Grafana sidecar will pick up
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: loki-datasource
  namespace: monitoring
  labels:
    grafana_datasource: "1"
type: Opaque
stringData:
  loki-datasource.yaml: |-
    apiVersion: 1
    datasources:
    - name: Loki
      type: loki
      access: proxy
      url: http://loki.monitoring.svc.cluster.local:3100
      version: 1
      isDefault: false
EOF

echo -e "${GREEN}Waiting for Loki to be ready...${NC}"
kubectl wait --for=condition=Ready pod -l app=loki -n monitoring --timeout=300s

echo ""
echo -e "${GREEN}=== Loki Setup Complete ===${NC}"
echo ""
echo "1. Go to Grafana: http://localhost/monitoring"
echo "2. Go to 'Explore' (Compass icon)"
echo "3. Select 'Loki' from the dropdown at the top"
echo "4. You can now query logs! (e.g. {namespace=\"monitoring\"})"
