variable "aws_region" {
  description = "AWS region to deploy LoanTrack infrastructure"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used for resource naming and tagging"
  type        = string
  default     = "loantrack"
}

variable "environment" {
  description = "Deployment environment (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}

# --- Networking ---
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "List of Availability Zones for multi-AZ subnets"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway to reduce dev/test costs (set false for prod HA)"
  type        = bool
  default     = true
}

# --- EKS ---
variable "eks_cluster_version" {
  description = "Kubernetes version for Amazon EKS"
  type        = string
  default     = "1.31"
}

variable "eks_node_instance_types" {
  description = "EC2 instance types for EKS managed node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "eks_node_desired_size" {
  description = "Desired number of EKS worker nodes"
  type        = number
  default     = 2
}

variable "eks_node_min_size" {
  description = "Minimum number of EKS worker nodes"
  type        = number
  default     = 1
}

variable "eks_node_max_size" {
  description = "Maximum number of EKS worker nodes"
  type        = number
  default     = 4
}

# --- RDS PostgreSQL ---
variable "db_instance_class" {
  description = "RDS PostgreSQL instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Initial allocated storage for RDS (GiB)"
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "loantrack"
}

variable "db_username" {
  description = "Master username for RDS PostgreSQL"
  type        = string
  default     = "loantrack_admin"
}

variable "db_multi_az" {
  description = "Enable Multi-AZ deployment for RDS (set true for prod)"
  type        = bool
  default     = false
}

# --- GitHub Actions OIDC ---
variable "github_org" {
  description = "GitHub username or organization owning the repository"
  type        = string
  default     = "Mohammedsulayman123"
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "loantrack-aws-eks-devops"
}

variable "github_branch" {
  description = "Branch allowed to assume the GitHub Actions deployment role"
  type        = string
  default     = "main"
}

# --- CloudWatch ---
variable "log_retention_days" {
  description = "CloudWatch log group retention in days"
  type        = number
  default     = 14
}
