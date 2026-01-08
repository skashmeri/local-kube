#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

CLUSTER_NAME="cicd-cluster"

echo -e "${YELLOW}=== Kind Cluster Shutdown Utility ===${NC}"
echo ""

# Check if kind is installed
if ! command -v kind &> /dev/null; then
    echo -e "${RED}Error: kind is not installed${NC}"
    exit 1
fi

# Check if cluster exists
if ! kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
    echo -e "${RED}Error: Cluster '${CLUSTER_NAME}' does not exist${NC}"
    echo "Available clusters:"
    kind get clusters
    exit 1
fi

echo "Current cluster status:"
docker ps --filter "name=cicd-cluster" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""

# Show menu options
echo "Select an option:"
echo "  1) Stop cluster (pause container - faster restart)"
echo "  2) Delete cluster (complete removal)"
echo "  3) Cancel"
echo ""
read -p "Enter choice [1-3]: " choice

case $choice in
    1)
        echo -e "${YELLOW}Stopping cluster containers...${NC}"
        
        # Get container names for this cluster
        CONTAINERS=$(docker ps --filter "name=${CLUSTER_NAME}" --format "{{.Names}}")
        
        if [ -z "$CONTAINERS" ]; then
            echo -e "${RED}No running containers found for cluster '${CLUSTER_NAME}'${NC}"
            exit 0
        fi
        
        for container in $CONTAINERS; do
            echo "Stopping container: $container"
            docker stop "$container"
        done
        
        echo ""
        echo -e "${GREEN}✓ Cluster stopped successfully${NC}"
        echo ""
        echo "To restart the cluster, run:"
        echo -e "${GREEN}  ./restart-cluster.sh${NC}"
        echo ""
        echo "Or manually with:"
        echo "  docker start ${CLUSTER_NAME}-control-plane"
        ;;
        
    2)
        echo -e "${YELLOW}This will permanently delete the cluster and all data.${NC}"
        read -p "Are you sure? (yes/no): " confirm
        
        if [ "$confirm" != "yes" ]; then
            echo "Cancelled."
            exit 0
        fi
        
        echo -e "${RED}Deleting cluster '${CLUSTER_NAME}'...${NC}"
        kind delete cluster --name "$CLUSTER_NAME"
        
        echo ""
        echo -e "${GREEN}✓ Cluster deleted successfully${NC}"
        echo ""
        echo "To create a new cluster, run:"
        echo -e "${GREEN}  ./setup-cluster.sh${NC}"
        ;;
        
    3)
        echo "Cancelled."
        exit 0
        ;;
        
    *)
        echo -e "${RED}Invalid choice${NC}"
        exit 1
        ;;
esac
