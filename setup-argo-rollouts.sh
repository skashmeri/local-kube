#!/bin/bash
set -e

echo "=== Setting up Argo Rollouts ==="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${YELLOW}kubectl not found. Please install kubectl first.${NC}"
    exit 1
fi

# Create namespace
echo -e "${GREEN}Creating argo-rollouts namespace...${NC}"
kubectl create namespace argo-rollouts || echo "Namespace 'argo-rollouts' already exists"

# Install Argo Rollouts
echo -e "${GREEN}Installing Argo Rollouts controller...${NC}"
kubectl apply -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml

# Wait for controller to be ready
echo -e "${GREEN}Waiting for Argo Rollouts controller to be ready...${NC}"
kubectl wait --for=condition=Available --timeout=300s deployment/argo-rollouts -n argo-rollouts

# Install kubectl plugin (Optional but recommended message)
echo ""
echo -e "${GREEN}=== Setting up Dashboard ===${NC}"

# Deploy Dashboard
echo -e "${GREEN}Deploying Argo Rollouts Dashboard...${NC}"
cat <<EOF | kubectl apply -n argo-rollouts -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: argo-rollouts-dashboard
  labels:
    app: argo-rollouts-dashboard
spec:
  replicas: 1
  selector:
    matchLabels:
      app: argo-rollouts-dashboard
  template:
    metadata:
      labels:
        app: argo-rollouts-dashboard
    spec:
      containers:
      - name: dashboard
        image: quay.io/argoproj/kubectl-argo-rollouts:latest
        command: ["/bin/kubectl-argo-rollouts", "dashboard", "--port", "3100"]
        ports:
        - containerPort: 3100
          name: dashboard
---
apiVersion: v1
kind: Service
metadata:
  name: argo-rollouts-dashboard
spec:
  selector:
    app: argo-rollouts-dashboard
  ports:
  - port: 3100
    targetPort: 3100
    name: dashboard
EOF

# Apply Istio Networking for Dashboard
echo -e "${GREEN}Applying Istio Networking for Dashboard...${NC}"
cat <<EOF | kubectl apply -f -
apiVersion: networking.istio.io/v1alpha3
kind: VirtualService
metadata:
  name: rollouts-dashboard-vs
  namespace: argo-rollouts
spec:
  hosts:
  - "*"
  gateways:
  - monitoring/monitoring-gateway
  http:
  - match:
    - uri:
        prefix: /rollouts
    route:
    - destination:
        host: argo-rollouts-dashboard.argo-rollouts.svc.cluster.local
        port:
          number: 3100
EOF

echo ""
echo -e "${GREEN}=== Argo Rollouts Setup Complete ===${NC}"
echo ""
echo -e "${GREEN}Dashboard Access:${NC}"
echo "  URL: http://localhost/rollouts"
echo ""
echo "To use the kubectl plugin for visualzation locally, install it via:"
echo "  curl -LO https://github.com/argoproj/argo-rollouts/releases/latest/download/kubectl-argo-rollouts-linux-amd64"
echo "  chmod +x ./kubectl-argo-rollouts-linux-amd64"
echo "  sudo mv ./kubectl-argo-rollouts-linux-amd64 /usr/local/bin/kubectl-argo-rollouts"
echo ""
echo "Then verify successful installation:"
echo "  kubectl argo rollouts version"
