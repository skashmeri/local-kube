#!/bin/bash
set -e

echo "=== Setting up Custom Metrics Demo ==="

# Colors for output
GREEN='\033[0;32m'
NC='\033[0m' # No Color

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo "kubectl not found. Please install kubectl first."
    exit 1
fi

echo -e "${GREEN}Deploying Demo Application...${NC}"
kubectl apply -f monitoring-demo/app.yaml

echo -e "${GREEN}Deploying ServiceMonitor (Metrics Scraping)...${NC}"
kubectl apply -f monitoring-demo/servicemonitor.yaml

echo -e "${GREEN}Deploying Grafana Dashboard...${NC}"
kubectl apply -f monitoring-demo/dashboard-configmap.yaml

echo -e "${GREEN}Waiting for app to be ready...${NC}"
kubectl wait --for=condition=Available --timeout=300s deployment/prometheus-example-app -n monitoring

echo -e "${GREEN}Exposing Demo App via Istio...${NC}"
cat <<EOF | kubectl apply -f -
apiVersion: networking.istio.io/v1alpha3
kind: VirtualService
metadata:
  name: prometheus-example-app-vs
  namespace: monitoring
spec:
  hosts:
  - "*"
  gateways:
  - monitoring-gateway
  http:
  - match:
    - uri:
        prefix: /demo
    route:
    - destination:
        host: prometheus-example-app.monitoring.svc.cluster.local
        port:
          number: 8080
EOF

echo ""
echo -e "${GREEN}=== Demo Setup Complete ===${NC}"
echo ""
echo "1. Generate Traffic: curl http://localhost/demo"
echo "2. View Dashboard:   http://localhost/monitoring (Dashboard: 'Demo Application Dashboard')"
