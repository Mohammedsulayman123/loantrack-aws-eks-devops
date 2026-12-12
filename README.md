<div align="center">

# LoanTrack — Cloud-Native Three-Tier DevOps & AWS EKS Deployment

**Production-style three-tier financial application deployed across Docker Compose, Minikube, and Amazon EKS using Terraform, Kustomize, AWS Secrets Manager, and GitHub Actions OIDC.**

[![AWS EKS](https://img.shields.io/badge/AWS-EKS%201.31-FF9900?style=for-the-badge&logo=amazonaws&logoColor=white)](./AWS_ARCHITECTURE.md)
[![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](./terraform)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-Kustomize%20%2B%20HPA-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white)](./k8s-eks)
[![FastAPI](https://img.shields.io/badge/FastAPI-Python%203.12-009688?style=for-the-badge&logo=fastapi&logoColor=white)](./backend/main.py)
[![PostgreSQL](https://img.shields.io/badge/Amazon%20RDS-PostgreSQL%2016-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)](./db/migrations/001_init.sql)
[![GitHub Actions](https://img.shields.io/badge/CI%2FCD-OIDC%20%2B%20Trivy-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)](./.github/workflows/ci-cd.yml)

</div>

---

## Live AWS EKS Preview

> Verified end-to-end on **Amazon EKS (`ap-southeast-2`)** with **Application Load Balancer**, **Amazon RDS PostgreSQL 16**, **AWS Secrets Manager**, **CloudWatch**, and **HPA (`2 -> 6` replicas under load)**. See [EVIDENCE.md](./EVIDENCE.md) for full CLI outputs and all 7 screenshots.

<p align="center">
  <img src="./docs/screenshots/01-live-loantrack-app.png" alt="Live LoanTrack Application on AWS EKS" width="85%" />
</p>

---

## Architecture Overview

```mermaid
flowchart TB
    User["User / Web Browser"] -->|HTTP/HTTPS| ALB["Application Load Balancer (Public Subnets)"]
    ALB -->|Target-Type: IP :8080| FE["Frontend Pods (x2)<br/>Nginx 1.27.2-alpine (Non-Root)"]
    FE -->|"/api/* -> backend:8000"| BE["Backend Pods (2..6 via HPA)<br/>FastAPI + asyncpg (Python 3.12-slim)"]
    BE -->|"TCP 5432 (DB_SSL=require)"| RDS["Amazon RDS PostgreSQL 16<br/>(Private Subnets, Encrypted)"]
    ESO["External Secrets Operator (IRSA)"] -->|Fetch Credentials| SM["AWS Secrets Manager"]
    ESO -->|Sync K8s Secret| BE
    FB["CloudWatch Agent / Fluent Bit"] -->|Ship Logs & Metrics| CW["Amazon CloudWatch + SNS Alarms"]
    GHA["GitHub Actions (OIDC)"] -->|Test, Trivy Scan & Push| ECR["Amazon ECR"]
    GHA -->|Deploy & Verify Rollout| FE
    GHA -->|Deploy & Verify Rollout| BE
```

---

## Tech Stack & Engineering Highlights

| Layer | Technology | Key Implementation Details |
| :--- | :--- | :--- |
| **Frontend** | `nginx:1.27.2-alpine` | Multi-stage Dockerfile, non-root `appuser` (`10001`), port `8080`, `/healthz` + `/api/` reverse proxy |
| **Backend** | Python `3.12-slim` + FastAPI | `asyncpg` connection pool with retry & TLS (`DB_SSL`), `/healthz` & `/readyz` probes, `pytest` suite |
| **Database** | PostgreSQL `16` | Local: StatefulSet/Docker; AWS: Private RDS (`publicly_accessible = false`), idempotent K8s migration `Job` |
| **Infrastructure** | Terraform (`>= 1.6`) | Modular VPC (Multi-AZ), NAT GW, EKS, ECR, RDS, IAM/IRSA, CloudWatch, S3 + DynamoDB remote state |
| **Kubernetes** | Kustomize (`k8s/` + `k8s-eks/`) | Shared base preserving Minikube; EKS overlay adds ALB `Ingress`, `ExternalSecret`, and `HPA` (`70%` CPU) |
| **CI/CD & Security** | GitHub Actions + Trivy | Zero static AWS keys (GitHub OIDC), container vulnerability scanning, immutable ECR tags, rollout verification |

---

## Quick Start

### Option A: Local Run via Docker Compose

```bash
git clone https://github.com/Mohammedsulayman123/loantrack-aws-eks-devops.git
cd loantrack-aws-eks-devops

cp .env.example .env
docker compose up -d
```

- **Frontend:** `http://localhost:3000`
- **Backend API:** `http://localhost:8000/loans`
- **Teardown:** `docker compose down`

---

### Option B: Local Run via Kubernetes (Minikube)

```bash
# One-command automated build, image load, apply, and rollout wait
bash scripts/deploy.sh
# or
make deploy
```

<details>
<summary>Manual Minikube step-by-step commands</summary>

```bash
minikube start --driver=docker

docker build -t loantrack-backend:v1.0.0 ./backend
minikube image load loantrack-backend:v1.0.0

docker build -t loantrack-frontend:v1.0.0 ./frontend
minikube image load loantrack-frontend:v1.0.0

cp k8s/secret.example.yaml k8s/secret.yaml
kubectl apply -f k8s/00-namespace.yaml -f k8s/01-configmap.yaml -f k8s/secret.yaml \
  -f k8s/03-postgres-init-configmap.yaml -f k8s/04-postgres.yaml \
  -f k8s/05-backend.yaml -f k8s/06-frontend.yaml

kubectl rollout status statefulset/postgres -n loantrack
kubectl rollout status deployment/backend -n loantrack
kubectl rollout status deployment/frontend -n loantrack

minikube service frontend-service -n loantrack
```

</details>

---

### Option C: Production-Style Cloud Deployment on AWS EKS

The AWS EKS architecture is provisioned with Terraform (`terraform/`), deployed via Kustomize (`k8s-eks/`), and automated with GitHub Actions OIDC (`.github/workflows/ci-cd.yml`).

- **Full Deployment Walkthrough:** [DEPLOYMENT.md](./DEPLOYMENT.md)
- **Cost Breakdown & Safe Cleanup:** [COST_ESTIMATION.md](./COST_ESTIMATION.md)
- **Live Evidence & HPA Scaling Proof:** [EVIDENCE.md](./EVIDENCE.md)

---

## Documentation Index

| Document | Description |
| :--- | :--- |
| **[AWS_ARCHITECTURE.md](./AWS_ARCHITECTURE.md)** | Full AWS request-flow diagram, component deep-dive, troubleshooting & interview Q&A |
| **[DEPLOYMENT.md](./DEPLOYMENT.md)** | Step-by-step AWS provisioning, EKS add-ons, CI/CD setup, and HPA load test guide |
| **[EVIDENCE.md](./EVIDENCE.md)** | Live verification logs, HPA `2 -> 6` scaling output, and AWS Console screenshots |
| **[TROUBLESHOOTING.md](./TROUBLESHOOTING.md)** | Common AWS EKS, ALB, RDS, External Secrets, and HPA errors and fixes |
| **[COST_ESTIMATION.md](./COST_ESTIMATION.md)** | Monthly AWS cost estimates (`dev` vs. `prod`) and safe `terraform destroy` order |
| **[BRANCHING.md](./BRANCHING.md)** | Git branching strategy and team workflow evaluation |
| **[ISSUES_FACED.md](./ISSUES_FACED.md)** | Technical post-mortems (`Symptom -> Diagnosis -> Root Cause -> Fix`) |
| **[AI_USAGE.md](./AI_USAGE.md)** | Audit log of AI tooling and engineering adjustments |
