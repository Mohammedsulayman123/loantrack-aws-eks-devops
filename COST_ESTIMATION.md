# LoanTrack – AWS Cost Estimation & Cleanup Guide

> Estimates are approximate for `us-east-1` on-demand pricing (730 hours/month) and intended for planning. Always verify in the AWS Pricing Calculator and set AWS Billing Budgets.

---

## 1. Estimated Monthly Cost (`dev` vs. `prod`)

| AWS Resource | `dev` Configuration | Est. `dev` / Month | `prod` Configuration | Est. `prod` / Month |
| :--- | :--- | :---: | :--- | :---: |
| **Amazon EKS Control Plane** | 1 cluster | ~\$73.00 | 1 cluster | ~\$73.00 |
| **EKS Worker Nodes (EC2)** | 2 × `t3.medium` (2 vCPU, 4 GiB) | ~\$60.74 | 3 × `t3.medium` | ~\$91.11 |
| **NAT Gateway** | 1 × NAT GW (`single_nat_gateway=true`) + ~10 GB data | ~\$33.30 | 2 × NAT GW (Multi-AZ) + ~50 GB data | ~\$68.00 |
| **Application Load Balancer** | 1 × ALB + low LCU | ~\$18.00 | 1 × ALB + moderate LCU | ~\$25.00 |
| **Amazon RDS PostgreSQL** | `db.t4g.micro`, Single-AZ, 20 GiB gp3 | ~\$14.00 | `db.t4g.small`, Multi-AZ, 50 GiB gp3 | ~\$58.00 |
| **AWS Secrets Manager** | 1 secret | ~\$0.40 | 1 secret | ~\$0.40 |
| **Amazon ECR & CloudWatch** | < 5 GB images, 14–30d logs | ~\$2.00 – \$5.00 | < 20 GB images, 30d logs | ~\$5.00 – \$15.00 |
| **Estimated Total** | | **~\$201 – \$205 / mo** | | **~\$320 – \$330 / mo** |

### Cost-Saving Tips for Learning/Testing
- Tear down the cluster immediately after testing (`terraform destroy`), or scale the EKS node group `desired_size = 0` when idle (note: EKS control plane ~\$0.10/hr still bills while the cluster exists).
- `single_nat_gateway = true` in `dev` saves ~\$32.85/month compared to 2 NAT Gateways.

---

## 2. Complete Resource Cleanup (Avoid Orphaned Charges)

> **Critical:** Delete Kubernetes `Ingress` resources *before* `terraform destroy` so the AWS Load Balancer Controller deletes the ALB and its Security Groups cleanly; otherwise `terraform destroy` will hang waiting on VPC dependencies.

```bash
# 1. Delete Kubernetes workloads and Ingress (removes ALB)
kubectl delete -k k8s-eks/

# 2. Verify ALB is deleted in EC2 console or CLI
aws elbv2 describe-load-balancers --region us-east-1

# 3. Destroy all Terraform-managed AWS infrastructure
cd terraform
terraform destroy -var-file=dev.tfvars
```
