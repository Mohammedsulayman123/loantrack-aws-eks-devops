# LoanTrack – AWS EKS Deployment Guide

> **Important:** Do not provision AWS resources without confirming budget/account permissions. Always run `terraform destroy` when finished testing to avoid ongoing charges.

---

## 1. Prerequisites

Install locally:
- **AWS CLI v2** (`aws --version`) authenticated to your AWS account
- **Terraform >= 1.6** (`terraform version`)
- **kubectl** (`kubectl version --client`)
- **Helm v3** (`helm version`) – for installing EKS cluster add-ons
- **Docker** (`docker --version`)

---

## 2. Manual AWS & GitHub Configuration Required

1. **Terraform Remote State Bootstrap (One-Time):**
   Create an S3 bucket and DynamoDB table for state locking:
   ```bash
   ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
   aws s3api create-bucket --bucket "loantrack-tfstate-${ACCOUNT_ID}" --region us-east-1
   aws s3api put-bucket-versioning --bucket "loantrack-tfstate-${ACCOUNT_ID}" --versioning-configuration Status=Enabled
   aws dynamodb create-table \
     --table-name loantrack-tfstate-lock \
     --attribute-definitions AttributeName=LockID,AttributeType=S \
     --key-schema AttributeName=LockID,KeyType=HASH \
     --billing-mode PAY_PER_REQUEST \
     --region us-east-1
   ```
2. **GitHub Repository Secrets & Variables:**
   After `terraform apply`, add the following in **GitHub Repo -> Settings -> Secrets and variables -> Actions**:
   - **Secret:** `AWS_ROLE_ARN` = `<terraform output github_actions_role_arn>`
   - **Variables (optional overrides):** `AWS_REGION` (`us-east-1`), `EKS_CLUSTER_NAME` (`loantrack-dev-eks`), `ECR_BACKEND_REPO` (`loantrack-dev-backend`), `ECR_FRONTEND_REPO` (`loantrack-dev-frontend`)
3. **EKS Access Entry for GitHub Actions Role:**
   Grant the GitHub Actions IAM role cluster admin/deploy access in EKS (via AWS Console -> EKS -> Cluster -> Access, or `aws eks create-access-entry`).

---

## 3. Provision Infrastructure with Terraform

```bash
cd terraform
cp environments/dev.tfvars.example dev.tfvars

terraform init \
  -backend-config="bucket=loantrack-tfstate-${ACCOUNT_ID}" \
  -backend-config="key=loantrack/dev/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=loantrack-tfstate-lock"

terraform plan -var-file=dev.tfvars -out=tfplan
terraform apply tfplan
```

Configure `kubectl`:
```bash
aws eks update-kubeconfig --name loantrack-dev-eks --region us-east-1
kubectl get nodes
```

---

## 4. Install EKS Cluster Add-ons (Helm)

1. **Metrics Server (for HPA):**
   ```bash
   kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
   ```
2. **AWS Load Balancer Controller:**
   ```bash
   helm repo add eks https://aws.github.io/eks-charts
   helm repo update
   helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
     -n kube-system \
     --set clusterName=loantrack-dev-eks \
     --set serviceAccount.create=true \
     --set serviceAccount.name=aws-load-balancer-controller \
     --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"="$(terraform -chdir=terraform output -raw alb_controller_role_arn)"
   ```
3. **External Secrets Operator (for AWS Secrets Manager):**
   ```bash
   helm repo add external-secrets https://charts.external-secrets.io
   helm upgrade --install external-secrets external-secrets/external-secrets \
     -n external-secrets --create-namespace
   ```
4. **CloudWatch Container Insights / Fluent Bit:**
   ```bash
   aws eks create-addon --cluster-name loantrack-dev-eks --addon-name amazon-cloudwatch-observability
   ```

---

## 5. Build, Push & Deploy LoanTrack to EKS

1. **Update `k8s-eks/external-secret.yaml`** with your `external_secrets_role_arn` from `terraform output`.
2. **Push to `main`** to trigger `.github/workflows/ci-cd.yml` (runs `pytest`, Trivy scan, ECR push, and `kubectl apply -k k8s-eks`).
3. **Verify deployment:**
   ```bash
   kubectl get pods,svc,ingress,hpa -n loantrack
   kubectl logs job/loantrack-db-migrate -n loantrack
   ```
   Open the `ADDRESS` shown by `kubectl get ingress loantrack-ingress -n loantrack` in your browser.

---

## 6. Demonstrate HPA Autoscaling

```bash
# Terminal 1: Watch HPA and pods
kubectl get hpa,pods -n loantrack -w

# Terminal 2: Generate load against backend service
kubectl run load-gen --rm -i --tty --restart=Never -n loantrack \
  --image=busybox:1.36 -- /bin/sh -c \
  "while true; do wget -q -O- http://backend-service:8000/loans >/dev/null; done"
```
Stop the load generator (`Ctrl+C`) and observe replicas scale back down to `2` after the 120s stabilization window.

---

## 7. Rolling Updates & Rollback

```bash
# Check rollout history
kubectl rollout history deployment/backend -n loantrack

# Rollback to previous revision if needed
kubectl rollout undo deployment/backend -n loantrack
kubectl rollout status deployment/backend -n loantrack
```

---

## 8. Preserving Local Minikube & Docker Compose

Local workflows remain unchanged:
- **Docker Compose:** `make docker-up` / `make docker-down`
- **Minikube:** `make deploy` (runs `scripts/deploy.sh` against `k8s/*.yaml`)
