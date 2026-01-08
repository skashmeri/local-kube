#!/bin/bash
set -e

echo "=== Setting up Kind CI/CD Cluster ==="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check for --all flag
SETUP_ALL=false
if [[ "$1" == "--all" ]]; then
    SETUP_ALL=true
fi

# Check if kind is installed
if ! command -v kind &> /dev/null; then
    echo -e "${YELLOW}Kind not found. Installing...${NC}"
    curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.20.0/kind-linux-amd64
    chmod +x ./kind
    sudo mv ./kind /usr/local/bin/kind
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${YELLOW}kubectl not found. Installing...${NC}"
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    chmod +x kubectl
    sudo mv kubectl /usr/local/bin/kubectl
fi

# Check if helm is installed
if ! command -v helm &> /dev/null; then
    echo -e "${YELLOW}Helm not found. Installing...${NC}"
    curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

# Create the cluster
echo -e "${GREEN}Creating Kind cluster...${NC}"
kind create cluster --config kind-config.yaml

# Add Istio Helm repo
echo -e "${GREEN}Adding Istio Helm repo...${NC}"
helm repo add istio https://istio-release.storage.googleapis.com/charts
helm repo update

# Install Istio Base
echo -e "${GREEN}Installing Istio Base...${NC}"
helm upgrade --install istio-base istio/base -n istio-system --create-namespace

# Install Istiod
echo -e "${GREEN}Installing Istiod...${NC}"
helm upgrade --install istiod istio/istiod -n istio-system --wait

# Install Istio Ingress Gateway
echo -e "${GREEN}Installing Istio Ingress Gateway...${NC}"
helm upgrade --install istio-ingressgateway istio/gateway \
  -n istio-system \
  --set service.type=NodePort \
  --set service.ports[0].name=http2 \
  --set service.ports[0].port=80 \
  --set service.ports[0].targetPort=80 \
  --set service.ports[0].nodePort=30000 \
  --set service.ports[1].name=https \
  --set service.ports[1].port=443 \
  --set service.ports[1].targetPort=443 \
  --set service.ports[1].nodePort=30001 \
  --wait

# Wait for Ingress Gateway to be ready
echo -e "${GREEN}Waiting for Istio Ingress Gateway to be ready...${NC}"
kubectl wait --namespace istio-system \
  --for=condition=Available deployment/istio-ingressgateway \
  --timeout=300s

# Wait for cluster to be ready
echo -e "${GREEN}Waiting for cluster nodes to be ready...${NC}"
kubectl wait --for=condition=Ready nodes --all --timeout=300s

# Create monitoring namespace
echo -e "${GREEN}Creating monitoring namespace...${NC}"
kubectl create namespace monitoring

echo ""
echo -e "${GREEN}=== Cluster Setup Complete ===${NC}"
echo ""
echo "Cluster Name: cicd-cluster"
echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "1. Install Monitoring Stack: ./setup-monitoring.sh"
echo "2. Install ArgoCD:           ./setup-argocd.sh"
echo "3. Install Argo Rollouts:    ./setup-argo-rollouts.sh"
echo "4. Install GitHub Runners:   ./setup-github-runners.sh"
echo ""
echo "Useful commands:"
echo "  kubectl get pods -A                    # View all pods"
echo "  kind delete cluster --name cicd-cluster  # Delete cluster"

if [ "$SETUP_ALL" = true ]; then
    echo ""
    echo "=== Running Full Setup (--all) ==="
    echo ""
    ./setup-monitoring.sh
    ./setup-argocd.sh
    ./setup-argo-rollouts.sh
    ./setup-loki.sh
    ./setup-custom-metrics.sh
fi
