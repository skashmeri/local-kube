#!/bin/bash
set -e

echo "=== Setting up Monitoring (Prometheus & Grafana) ==="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if helm is installed
if ! command -v helm &> /dev/null; then
    echo -e "${YELLOW}Helm not found. Please install helm first.${NC}"
    exit 1
fi

# Add prometheus-community helm repo
echo -e "${GREEN}Adding prometheus-community helm repo...${NC}"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Install kube-prometheus-stack
echo -e "${GREEN}Installing kube-prometheus-stack...${NC}"
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --set grafana.service.type=ClusterIP \
  --set grafana.ingress.enabled=false \
  --set "grafana.grafana\.ini.server.root_url=%(protocol)s://%(domain)s:%(http_port)s/monitoring" \
  --set "grafana.grafana\.ini.server.serve_from_sub_path=true"

# Wait for Grafana to be ready
echo -e "${GREEN}Waiting for Grafana to be ready...${NC}"
kubectl wait --for=condition=Available --timeout=300s deployment/prometheus-grafana -n monitoring

# Apply Istio Networking for Grafana
echo -e "${GREEN}Applying Istio Networking...${NC}"
cat <<EOF | kubectl apply -f -
apiVersion: networking.istio.io/v1alpha3
kind: Gateway
metadata:
  name: monitoring-gateway
  namespace: monitoring
spec:
  selector:
    istio: ingressgateway
  servers:
  - port:
      number: 80
      name: http
      protocol: HTTP
    hosts:
    - "*"
---
apiVersion: networking.istio.io/v1alpha3
kind: VirtualService
metadata:
  name: grafana-vs
  namespace: monitoring
spec:
  hosts:
  - "*"
  gateways:
  - monitoring-gateway
  http:
  - match:
    - uri:
        prefix: /monitoring
    route:
    - destination:
        host: prometheus-grafana.monitoring.svc.cluster.local
        port:
          number: 80
EOF

# Get Grafana admin password
GRAFANA_PASSWORD=$(kubectl get secret --namespace monitoring prometheus-grafana -o jsonpath="{.data.admin-password}" | base64 --decode ; echo)

echo ""
echo -e "${GREEN}=== Monitoring Setup Complete ===${NC}"
echo ""
echo -e "${GREEN}Grafana Access:${NC}"
echo "  URL: http://localhost/monitoring"
echo "  Username: admin"
echo "  Password: $GRAFANA_PASSWORD"
echo ""
