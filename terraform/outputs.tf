output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs (ALB)"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs (EKS nodes & RDS)"
  value       = module.vpc.private_subnet_ids
}

output "ecr_backend_repository_url" {
  description = "ECR repository URL for backend image"
  value       = module.ecr.backend_repository_url
}

output "ecr_frontend_repository_url" {
  description = "ECR repository URL for frontend image"
  value       = module.ecr.frontend_repository_url
}

output "eks_cluster_name" {
  description = "Amazon EKS cluster name"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Amazon EKS API server endpoint"
  value       = module.eks.cluster_endpoint
}

output "rds_endpoint" {
  description = "RDS PostgreSQL endpoint (host:port)"
  value       = module.rds.db_endpoint
}

output "rds_address" {
  description = "RDS PostgreSQL hostname"
  value       = module.rds.db_address
}

output "rds_secret_arn" {
  description = "AWS Secrets Manager ARN holding RDS credentials"
  value       = module.rds.db_secret_arn
}

output "alb_controller_role_arn" {
  description = "IRSA role ARN for AWS Load Balancer Controller"
  value       = module.iam.alb_controller_role_arn
}

output "external_secrets_role_arn" {
  description = "IRSA role ARN for External Secrets Operator"
  value       = module.iam.external_secrets_role_arn
}

output "cloudwatch_agent_role_arn" {
  description = "IRSA role ARN for CloudWatch Container Insights / Fluent Bit"
  value       = module.iam.cloudwatch_agent_role_arn
}

output "github_actions_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions via OIDC"
  value       = module.iam.github_actions_role_arn
}

output "cloudwatch_app_log_group" {
  description = "CloudWatch log group for LoanTrack application workloads"
  value       = module.cloudwatch.application_log_group_name
}
