#!/bin/bash
set -e

echo "=== Setting up ArgoCD ==="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${YELLOW}kubectl not found. Please install kubectl first.${NC}"
    exit 1
fi

# Install ArgoCD
echo -e "${GREEN}Installing ArgoCD...${NC}"
# Check if namespace exists
if ! kubectl get namespace argocd &> /dev/null; then
    kubectl create namespace argocd
else
    echo "Namespace 'argocd' already exists."
fi

kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for ArgoCD to be ready
echo -e "${GREEN}Waiting for ArgoCD to be ready...${NC}"
kubectl wait --for=condition=Available --timeout=300s deployment/argocd-server -n argocd

# Patch ArgoCD server to use NodePort
echo -e "${GREEN}Patching ArgoCD service to use NodePort 30080...${NC}"
kubectl patch svc argocd-server -n argocd -p '{"spec": {"type": "NodePort", "ports": [{"port": 80, "nodePort": 30080}]}}'

# Get ArgoCD initial admin password
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

echo ""
echo -e "${GREEN}=== ArgoCD Setup Complete ===${NC}"
echo ""
echo -e "${GREEN}ArgoCD Access:${NC}"
echo "  URL: https://localhost:30080"
echo "  Username: admin"
echo "  Password: $ARGOCD_PASSWORD"
echo ""
echo "Note: You may need to accept the self-signed certificate warning in your browser."
