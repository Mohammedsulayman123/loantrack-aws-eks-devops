# LoanTrack – AWS EKS Cloud-Native Architecture & Interview Guide

## 1. End-to-End Request Flow Diagram

```
                          ┌─────────────────────────────┐
                          │     User / Web Browser      │
                          └──────────────┬──────────────┘
                                         │ HTTPS / HTTP (Port 80/443)
                                         ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ AWS VPC (10.0.0.0/16)                                                        │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────────┐  │
│  │ Public Subnets (AZ-a, AZ-b)                                            │  │
│  │  ┌──────────────────────────┐        ┌──────────────────────────────┐  │  │
│  │  │ Application Load Balancer│        │ Internet Gateway + NAT GW    │  │  │
│  │  │ (AWS LB Controller)      │        │ (Outbound ECR/SSM/CloudWatch)│  │  │
│  │  └────────────┬─────────────┘        └──────────────────────────────┘  │  │
│  └───────────────┼────────────────────────────────────────────────────────┘  │
│                  │ Target-Type: IP (Port 8080)                               │
│  ┌───────────────▼────────────────────────────────────────────────────────┐  │
│  │ Private Subnets (AZ-a, AZ-b) — Amazon EKS Worker Nodes (t3.medium)     │  │
│  │                                                                        │  │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │  │
│  │  │ Namespace: loantrack                                             │  │  │
│  │  │                                                                  │  │  │
│  │  │  ┌──────────────────────┐   /api/* -> backend:8000  ┌─────────┐  │  │  │
│  │  │  │ Frontend Pods (x2)   │ ────────────────────────► │ Backend │  │  │  │
│  │  │  │ Nginx 1.27.2-alpine  │                           │ Pods    │  │  │  │
│  │  │  │ Port 8080 (non-root) │                           │ (2..6)  │  │  │  │
│  │  │  └──────────────────────┘                           │ HPA     │  │  │  │
│  │  │                                                     └────┬────┘  │  │  │
│  │  │  ┌──────────────────────┐                                │       │  │  │
│  │  │  │ External Secrets Op. │◄── IRSA ──► AWS Secrets Mgr    │       │  │  │
│  │  │  │ -> loantrack-secret  │                                │       │  │  │
│  │  │  └──────────────────────┘                                │       │  │  │
│  │  └──────────────────────────────────────────────────────────┼───────┘  │  │
│  │                                                             │          │  │
│  │                  PostgreSQL TCP 5432 (SSL: require)         │          │  │
│  │                                                             ▼          │  │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │  │
│  │  │ Amazon RDS PostgreSQL 16 (Private DB Subnet Group)               │  │  │
│  │  │ SG allows 5432 ONLY from EKS Node Security Group                 │  │  │
│  │  └──────────────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Component Deep-Dive & Interview Preparation

### 2.1 AWS VPC, Subnets, IGW & NAT Gateway
- **What it does:** Isolates all AWS resources in a private virtual network (`10.0.0.0/16`) split into public subnets (ALB, NAT Gateway) and private subnets (EKS nodes, RDS).
- **Why we need it:** Prevents direct internet access to worker nodes and the database while allowing controlled ingress through the ALB and outbound internet access (for pulling container images or AWS APIs) via NAT Gateway.
- **How it communicates:** Public subnets route `0.0.0.0/0` to the Internet Gateway (IGW). Private subnets route `0.0.0.0/0` to the NAT Gateway. Subnets are tagged with `kubernetes.io/role/elb` and `kubernetes.io/role/internal-elb` so the AWS Load Balancer Controller discovers them automatically.
- **Problem it solves:** Network segmentation and blast-radius containment.
- **Troubleshooting:** Check route tables (`aws ec2 describe-route-tables`), subnet tags, and NACL/Security Group rules if pods cannot reach ECR or ALB cannot register targets.
- **Interview Questions:**
  1. *Why put EKS worker nodes in private subnets if the app is public-facing?* (Only the ALB needs a public IP; keeping nodes private blocks direct SSH/port scans.)
  2. *What is the difference between `single_nat_gateway = true` and one NAT GW per AZ?* (Cost vs. AZ fault tolerance; single NAT GW saves ~$32/mo in dev, per-AZ NAT prevents cross-AZ failure in prod.)

### 2.2 Amazon EKS & IRSA (IAM Roles for Service Accounts)
- **What it does:** Managed Kubernetes control plane (`1.31`) with a managed EC2 node group (`t3.medium`) and an OIDC identity provider.
- **Why we need it:** Eliminates managing etcd and control-plane upgrades while enabling fine-grained pod-level IAM permissions via IRSA instead of broad node-level IAM roles.
- **How it communicates:** Pods present a projected OIDC JWT token to AWS STS (`AssumeRoleWithWebIdentity`) to obtain short-lived credentials scoped to their `ServiceAccount`.
- **Problem it solves:** Least-privilege access per microservice without static AWS keys.
- **Troubleshooting:** Verify `eks.amazonaws.com/role-arn` annotation on the `ServiceAccount`, trust policy `sub` claim (`system:serviceaccount:<ns>:<sa>`), and OIDC provider thumbprint.
- **Interview Questions:**
  1. *How does IRSA work under the hood?* (EKS OIDC issuer + projected ServiceAccount token + IAM trust policy condition on `sub` and `aud`.)
  2. *What is the difference between `target-type: instance` and `target-type: ip` on ALB?* (`ip` routes directly to pod IPs via VPC CNI, avoiding an extra NodePort hop.)

### 2.3 AWS Load Balancer Controller & Ingress
- **What it does:** Watches Kubernetes `Ingress` resources (`ingressClassName: alb`) and provisions an AWS Application Load Balancer (ALB) with target groups pointing to pod IPs.
- **Why we need it:** Exposes the `frontend-service` (`ClusterIP`) to the internet with L7 HTTP/HTTPS routing and health checks (`/healthz`).
- **How it communicates:** ALB forwards traffic on port `8080` to Frontend Nginx pods; Nginx proxies `/api/*` internally to `backend:8000`.
- **Problem it solves:** Eliminates manual ALB/TargetGroup wiring and replaces Minikube's `NodePort` with a production L7 load balancer.
- **Troubleshooting:** Inspect `kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller` and `kubectl describe ingress loantrack-ingress -n loantrack`.
- **Interview Questions:**
  1. *Why use ALB Ingress instead of `Service type: LoadBalancer` (CLB/NLB)?* (ALB supports L7 path/host routing, ACM TLS termination, WAF integration, and target-type `ip`.)

### 2.4 Amazon RDS PostgreSQL & AWS Secrets Manager
- **What it does:** Managed PostgreSQL 16 in private subnets (`publicly_accessible = false`, encrypted at rest, automated backups) with credentials generated by Terraform and stored in AWS Secrets Manager.
- **Why we need it:** Replaces the in-cluster `postgres` StatefulSet for production durability, automated patching, and backups.
- **How it communicates:** External Secrets Operator (ESO) authenticates via IRSA, reads `loantrack-dev/rds/credentials` from Secrets Manager, and syncs it into Kubernetes Secret `loantrack-secret`. Backend pods read `DB_HOST`, `DB_NAME`, `POSTGRES_USER`, `POSTGRES_PASSWORD` from that Secret and connect over TLS (`DB_SSL=require`).
- **Problem it solves:** Eliminates stateful DB management in K8s and prevents storing DB passwords in Git.
- **Troubleshooting:** Verify RDS Security Group allows TCP `5432` from the EKS cluster SG, check `kubectl describe externalsecret loantrack-rds-secret -n loantrack`, and check `backend` `/readyz` logs.
- **Interview Questions:**
  1. *Why not run PostgreSQL in a Kubernetes StatefulSet in production?* (RDS handles automated backups, Multi-AZ failover, minor upgrades, and storage scaling out of the box.)
  2. *How do you keep secrets out of Git while still using GitOps/Kustomize?* (Store only the Secret Manager key reference in `ExternalSecret`; ESO fetches values at runtime via IRSA.)

### 2.5 Amazon ECR & GitHub Actions OIDC CI/CD
- **What it does:** Private Docker registries (`loantrack-dev-backend`, `loantrack-dev-frontend`) with immutable tags and scan-on-push, fed by GitHub Actions using OIDC.
- **Why we need it:** Automates testing (`pytest`), vulnerability scanning (Trivy), immutable image tagging (`sha-<7chars>`, `v1.0.<run>`), and zero-downtime EKS rollouts.
- **How it communicates:** GitHub Actions requests an OIDC token from `token.actions.githubusercontent.com`, exchanges it with AWS STS for temporary credentials, pushes to ECR, and runs `kubectl apply -k k8s-eks` + `kubectl rollout status`.
- **Problem it solves:** Removes long-lived `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets from GitHub.
- **Troubleshooting:** Check IAM trust policy `sub` condition (`repo:<org>/<repo>:ref:refs/heads/main`) and `eks:DescribeCluster` / EKS `aws-auth` or Access Entry permissions.
- **Interview Questions:**
  1. *Why use GitHub OIDC instead of IAM user access keys?* (Short-lived STS tokens scoped to a specific repo and branch eliminate static key rotation and leak risk.)

### 2.6 HPA & Amazon CloudWatch Monitoring
- **What it does:** `HorizontalPodAutoscaler` (`backend-hpa`) scales backend pods between `2` and `6` replicas based on CPU (70%) and Memory (80%) utilization, while CloudWatch collects container logs and triggers alarms on backend errors.
- **Why we need it:** Handles traffic spikes automatically and provides centralized log retention and alerting.
- **How it communicates:** Metrics Server scrapes kubelet cAdvisor metrics; HPA controller adjusts `Deployment/backend` replica count. Fluent Bit DaemonSet ships stdout/stderr logs to `/aws/eks/<cluster>/application`.
- **Problem it solves:** Prevents manual scaling during load spikes and preserves logs after pods terminate.
- **Troubleshooting:** If `kubectl get hpa -n loantrack` shows `<unknown>`, verify `metrics-server` is running in `kube-system` and pods have `resources.requests` defined.
- **Interview Questions:**
  1. *What happens if a Deployment has no `resources.requests.cpu` set?* (HPA cannot compute CPU utilization percentage and will report `<unknown>`.)
