# Deploying Kapp to Azure Kubernetes Service (AKS)

## Prerequisites

Install and authenticate the following tools before proceeding:

| Tool | Minimum Version | Install |
|---|---|---|
| Azure CLI (`az`) | 2.60+ | https://learn.microsoft.com/cli/azure/install-azure-cli |
| kubectl | 1.29+ | `az aks install-cli` or https://kubernetes.io/docs/tasks/tools/ |
| Terraform | 1.7+ | https://developer.hashicorp.com/terraform/install |
| Helm | 3.14+ | https://helm.sh/docs/intro/install/ |
| Docker Desktop | 24+ | https://www.docker.com/products/docker-desktop |

Authenticate with Azure:

```bash
az login
az account set --subscription "<your-subscription-id>"
```

---

## 1. Provision Infrastructure with Terraform

```bash
cd terraform

# Copy example vars and fill in your subscription ID
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — at minimum set subscription_id

terraform init
terraform plan
terraform apply
```

After `apply` completes, note the outputs — you will need them in later steps:

```
acr_login_server        = "kappdevacr.azurecr.io"
acr_name                = "kappdevacr"
aks_cluster_name        = "kapp-dev-aks"
aks_kube_config_command = "az aks get-credentials --resource-group kapp-dev-rg --name kapp-dev-aks"
```

---

## 2. Configure kubectl

Run the command printed by the `aks_kube_config_command` output:

```bash
az aks get-credentials --resource-group kapp-dev-rg --name kapp-dev-aks
kubectl get nodes   # should list 2 Ready nodes
```

---

## 3. Build and Push the Docker Image to ACR

Replace `<ACR_NAME>` and `<ACR_LOGIN_SERVER>` with the Terraform output values.

```bash
# Authenticate Docker with ACR using your az login session (no password needed)
az acr login --name <ACR_NAME>

# Build from the project root (where the Dockerfile lives)
docker build -t <ACR_LOGIN_SERVER>/kapp:latest .

# Push to ACR
docker push <ACR_LOGIN_SERVER>/kapp:latest
```

---

## 4. Update the Kubernetes Deployment Image

Open `k8s/deployment.yaml` and replace the image placeholder with your real ACR login server:

```yaml
# Before:
image: <ACR_LOGIN_SERVER>/kapp:latest

# After (example):
image: kappdevacr.azurecr.io/kapp:latest
```

---

## 5. Install the NGINX Ingress Controller

This only needs to be done once per cluster.

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace
```

Wait for the controller to get a public IP:

```bash
kubectl get svc -n ingress-nginx ingress-nginx-controller --watch
# Note the EXTERNAL-IP once it appears (may take 1-2 minutes)
```

---

## 6. Deploy to AKS

Apply manifests in order:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/hpa.yaml
kubectl apply -f k8s/ingress.yaml
```

Verify the rollout:

```bash
kubectl rollout status deployment/kapp -n kapp
kubectl get pods -n kapp
```

---

## 7. Access the Application

### Option A — Port-forward (no domain required, good for dev/testing)

```bash
kubectl port-forward svc/kapp 8080:80 -n kapp
```

Open in your browser:
- Swagger UI: http://localhost:8080/swagger
- API: http://localhost:8080/weatherforecast

### Option B — Via Ingress (production)

1. Point `kapp.yourdomain.com` at the NGINX ingress external IP via a DNS A record (or add it to your local `hosts` file for testing).
2. Update the `host` field in `k8s/ingress.yaml` to your actual domain and re-apply.
3. Visit:
   - Swagger UI: http://kapp.yourdomain.com/swagger
   - API: http://kapp.yourdomain.com/weatherforecast

### Optional: Enable TLS with cert-manager

```bash
helm repo add jetstack https://charts.jetstack.io
helm repo update
helm install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --set crds.enabled=true
```

Then uncomment the `cert-manager.io/cluster-issuer` annotation and the `tls` block in `k8s/ingress.yaml`.

---

## Tear Down

```bash
# Remove all Kubernetes resources
kubectl delete namespace kapp

# Destroy Azure infrastructure
cd terraform
terraform destroy
```
