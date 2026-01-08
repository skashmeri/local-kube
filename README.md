# Local CI/CD Kubernetes Cluster with Kind

This setup creates a minimal local Kubernetes cluster optimized for CI/CD workflows with ArgoCD and GitHub Actions runners.

## Prerequisites

- Docker installed and running
- At least 4GB RAM available
- Linux or macOS (Windows WSL2 also works)

## Quick Start

### 1. Create the Cluster (Full Stack)
```bash
chmod +x setup-cluster.sh
./setup-cluster.sh --all
```
This single command sets up the Cluster, Istio, Monitoring, ArgoCD, Rollouts, and a Demo App.

### Or Install Components Individually

#### 1. Base Cluster (Kind + Istio)
```bash
./setup-cluster.sh
```


### 2. Install Monitoring (Prometheus & Grafana)
```bash
chmod +x setup-monitoring.sh
./setup-monitoring.sh
```

### 3. Install ArgoCD
```bash
chmod +x setup-argocd.sh
./setup-argocd.sh
```

### 4. Install Argo Rollouts
```bash
chmod +x setup-argo-rollouts.sh
./setup-argo-rollouts.sh
```

### 6. Logging (Loki & Promtail)
```bash
chmod +x setup-loki.sh
./setup-loki.sh
```

### 7. Custom Metrics Demo
```bash
./setup-custom-metrics.sh
```

### 7. Install GitHub Actions Runners
```bash
chmod +x setup-github-runners.sh
./setup-github-runners.sh
```

## Access Points

### Grafana (Monitoring)
- **URL**: http://localhost/monitoring
- **Username**: admin
- **Password**: (shown after setup-monitoring.sh completes)

### Argo Rollouts Dashboard
- **URL**: http://localhost/rollouts
- **Note**: No authentication (read-only view by default)

### ArgoCD UI
- **URL**: https://localhost:30080
- **Username**: admin
- **Password**: (shown after setup-argocd.sh completes)

### ArgoCD CLI

Install the CLI:
```bash
curl -sSL -o argocd https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
chmod +x argocd
sudo mv argocd /usr/local/bin/argocd
```

Login:
```bash
argocd login localhost:30080 --username admin --password <your-password> --insecure
```

## Using GitHub Actions Runners

In your GitHub workflow, use the labels you configured:

```yaml
name: CI Pipeline
on: [push]

jobs:
  build:
    runs-on: [self-hosted, kind, local-cicd]
    steps:
      - uses: actions/checkout@v3
      - name: Run tests
        run: |
          echo "Running on local Kind cluster!"
          kubectl version
```

## Deploying Applications with ArgoCD

### Method 1: Using the UI
1. Navigate to http://localhost:30080
2. Click "New App"
3. Fill in your repository details
4. Click "Create"

### Method 2: Using kubectl

Edit `sample-argocd-app.yaml` with your repository details:
```bash
kubectl apply -f sample-argocd-app.yaml
```

### Method 3: Using ArgoCD CLI

```bash
argocd app create my-app \
  --repo https://github.com/your-org/your-repo.git \
  --path k8s/manifests \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default \
  --sync-policy automated
```

## Useful Commands

### Cluster Management
```bash
# View all pods across namespaces
kubectl get pods -A

# Check cluster info
kubectl cluster-info --context kind-cicd-cluster

# Stop the cluster (pause - quick restart)
./shutdown-cluster.sh
# Then select option 1

# Restart a stopped cluster
./restart-cluster.sh

# Delete the cluster completely
./shutdown-cluster.sh
# Then select option 2
# Or directly: kind delete cluster --name cicd-cluster

# Recreate the cluster from scratch
./setup-cluster.sh
```

### ArgoCD
```bash
# List applications
argocd app list

# Sync an application
argocd app sync my-app

# Get application details
argocd app get my-app

# View application logs
kubectl logs -n argocd deployment/argocd-server -f
```

### GitHub Actions Runners
```bash
# List runners
kubectl get runners -n github-runners

# View runner logs
kubectl logs -n github-runners -l app.kubernetes.io/name=actions-runner

# Scale runners
kubectl scale runnerdeployment github-runner -n github-runners --replicas=3

# Delete runners
kubectl delete runnerdeployment github-runner -n github-runners
```

## Resource Usage

This minimal setup uses approximately:
- **CPU**: 2 cores
- **Memory**: 4GB RAM
- **Disk**: 10GB

You can adjust resources by modifying the Kind configuration or runner deployment specs.

## Troubleshooting

### ArgoCD not accessible
```bash
# Check ArgoCD pods
kubectl get pods -n argocd

# Check service
kubectl get svc -n argocd

# Restart ArgoCD server
kubectl rollout restart deployment argocd-server -n argocd
```

### GitHub runners not showing up
```bash
# Check runner controller logs
kubectl logs -n actions-runner-system deployment/arc-actions-runner-controller

# Check runner pods
kubectl get pods -n github-runners

# Verify PAT is valid
kubectl get secret -n actions-runner-system
```

### Cluster won't start
```bash
# Check Docker is running
docker ps

# Delete and recreate
kind delete cluster --name cicd-cluster
./setup-cluster.sh
```

## Architecture

```mermaid
graph TB
    subgraph "Local Machine (Host)"
        Browser([Access via Browser])
        
        subgraph "Kind Cluster (cicd-cluster)"
            Gateway[Istio Ingress Gateway]
            
            subgraph "Monitoring Namespace"
                Grafana[Grafana]
                Prometheus[Prometheus]
                Loki[Loki]
                Promtail[Promtail]
            end
            
            subgraph "Argo Namespace"
                ArgoCD[ArgoCD]
            end

            subgraph "Rollouts Namespace"
                Rollouts[Argo Rollouts]
                RolloutDash[Rollouts Dashboard]
            end
            
            subgraph "GitHub Runners"
                ARC[GitHub Actions Runners]
            end
            
            subgraph "Apps"
                App[Sample App]
            end
        end
    end

    %% Routing
    Browser -->|80 /monitoring| Gateway
    Browser -->|80 /rollouts| Gateway
    Browser -->|30080| ArgoCD
    
    Gateway --> Grafana
    Gateway --> RolloutDash
    Gateway --> App
    
    %% Monitoring Flow
    Prometheus -.->|Scrapes| App
    Promtail -.->|Collects Logs| App
    Promtail -.-> Loki
    Grafana -->|Queries| Prometheus
    Grafana -->|Queries| Loki
    
    %% GitOps Flow
    ArgoCD -->|Deploys| App
    ArgoCD -->|Manages| Rollouts
    
    %% External Connections
    ARC <--> GitHub[(GitHub Actions)]
    ArgoCD <--> GitHub
```

## CI/CD Workflow Example

1. Developer pushes code to GitHub
2. GitHub Actions runner (in cluster) picks up the job
3. Runner builds/tests the application
4. Runner updates Kubernetes manifests in Git
5. ArgoCD detects changes and syncs to cluster
6. Application is deployed automatically

## Best Practices

1. **Use Git for everything**: Store all manifests in Git repositories
2. **Separate environments**: Use different namespaces or clusters for dev/staging/prod
3. **Resource limits**: Always set resource requests and limits
4. **Monitor runners**: Keep an eye on runner pod status and logs
5. **Backup**: Export ArgoCD configurations regularly
6. **Security**: Use RBAC and limit runner permissions

## Cleanup

### Temporary Shutdown (keeps data)

If you want to stop the cluster but keep it for later:

```bash
./shutdown-cluster.sh
# Select option 1 (Stop cluster)
```

This pauses the Docker containers without deleting data. To restart:

```bash
./restart-cluster.sh
```

### Complete Removal

To completely remove everything:

```bash
# Delete the cluster
./shutdown-cluster.sh
# Select option 2 (Delete cluster)

# Or use kind directly
kind delete cluster --name cicd-cluster

# Remove downloaded binaries (optional)
sudo rm /usr/local/bin/kind
sudo rm /usr/local/bin/kubectl
sudo rm /usr/local/bin/helm
sudo rm /usr/local/bin/argocd
```

## Next Steps

1. Set up a GitHub repository with Kubernetes manifests
2. Create a GitHub Actions workflow
3. Deploy your first application via ArgoCD
4. Configure webhooks for automatic syncing
5. Set up monitoring (Prometheus/Grafana)

## Additional Resources

- [Kind Documentation](https://kind.sigs.k8s.io/)
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [Actions Runner Controller](https://github.com/actions/actions-runner-controller)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
