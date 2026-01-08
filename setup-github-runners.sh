#!/bin/bash
set -e

echo "=== Installing GitHub Actions Runner Controller ==="

# You need to provide your GitHub PAT
read -p "Enter your GitHub Personal Access Token (with repo and admin:org scope): " GITHUB_PAT
read -p "Enter your GitHub organization or username: " GITHUB_ORG

if [ -z "$GITHUB_PAT" ] || [ -z "$GITHUB_ORG" ]; then
    echo "Error: GitHub PAT and Org/Username are required"
    exit 1
fi

# Install cert-manager (required for ARC)
echo "Installing cert-manager..."
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.2/cert-manager.yaml

# Wait for cert-manager to be ready
echo "Waiting for cert-manager to be ready..."
kubectl wait --for=condition=Available --timeout=300s deployment/cert-manager -n cert-manager
kubectl wait --for=condition=Available --timeout=300s deployment/cert-manager-webhook -n cert-manager

# Add ARC Helm repo
echo "Adding Actions Runner Controller Helm repo..."
helm repo add actions-runner-controller https://actions-runner-controller.github.io/actions-runner-controller
helm repo update

# Install Actions Runner Controller
echo "Installing Actions Runner Controller..."
helm install arc \
    --namespace actions-runner-system \
    --create-namespace \
    actions-runner-controller/actions-runner-controller \
    --set authSecret.github_token="$GITHUB_PAT" \
    --wait

# Create namespace for runners
kubectl create namespace github-runners || true

# Create RunnerDeployment
cat <<EOF | kubectl apply -f -
apiVersion: actions.summerwind.dev/v1alpha1
kind: RunnerDeployment
metadata:
  name: github-runner
  namespace: github-runners
spec:
  replicas: 2
  template:
    spec:
      organization: $GITHUB_ORG
      labels:
        - self-hosted
        - kind
        - local-cicd
      resources:
        limits:
          cpu: "1.0"
          memory: "2Gi"
        requests:
          cpu: "500m"
          memory: "1Gi"
EOF

echo ""
echo "=== GitHub Actions Runner Controller installed ==="
echo ""
echo "Runner details:"
echo "  Organization: $GITHUB_ORG"
echo "  Namespace: github-runners"
echo "  Replicas: 2"
echo "  Labels: self-hosted, kind, local-cicd"
echo ""
echo "Check runner status:"
echo "  kubectl get runners -n github-runners"
echo "  kubectl get runnerdeployments -n github-runners"
