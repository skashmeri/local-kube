#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

CLUSTER_NAME="cicd-cluster"

echo -e "${YELLOW}=== Restarting Kind Cluster ===${NC}"
echo ""

# Check if Docker is running
if ! docker info &> /dev/null; then
    echo -e "${RED}Error: Docker is not running${NC}"
    exit 1
fi

# Check for stopped containers
STOPPED_CONTAINERS=$(docker ps -a --filter "name=${CLUSTER_NAME}" --filter "status=exited" --format "{{.Names}}")

if [ -z "$STOPPED_CONTAINERS" ]; then
    echo -e "${RED}No stopped containers found for cluster '${CLUSTER_NAME}'${NC}"
    echo ""
    echo "The cluster may already be running or has been deleted."
    echo "Check running clusters:"
    kind get clusters
    exit 1
fi

echo "Found stopped containers:"
echo "$STOPPED_CONTAINERS"
echo ""

# Start the containers
echo -e "${GREEN}Starting cluster containers...${NC}"
for container in $STOPPED_CONTAINERS; do
    echo "Starting: $container"
    docker start "$container"
done

# Wait a moment for containers to initialize
echo ""
echo -e "${YELLOW}Waiting for cluster to be ready...${NC}"
sleep 5

# Verify cluster is accessible
if kubectl cluster-info --context "kind-${CLUSTER_NAME}" &> /dev/null; then
    echo ""
    echo -e "${GREEN}✓ Cluster restarted successfully!${NC}"
    echo ""
    echo "Cluster info:"
    kubectl cluster-info --context "kind-${CLUSTER_NAME}"
    echo ""
    echo "Access points:"
    echo "  Grafana:   http://localhost/monitoring"
    echo "  ArgoCD UI: https://localhost:30080"
    echo ""
    echo "Useful commands:"
    echo "  kubectl get pods -A              # Check all pods"
    echo "  kubectl get nodes                # Check node status"
else
    echo ""
    echo -e "${YELLOW}Warning: Cluster started but kubectl cannot connect yet${NC}"
    echo "Wait a few moments and try: kubectl get nodes"
fi
