locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

module "vpc" {
  source = "./modules/vpc"

  name_prefix        = local.name_prefix
  cluster_name       = "${local.name_prefix}-eks"
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
  single_nat_gateway = var.single_nat_gateway
}

module "ecr" {
  source = "./modules/ecr"

  name_prefix = local.name_prefix
}

module "eks" {
  source = "./modules/eks"

  cluster_name            = "${local.name_prefix}-eks"
  cluster_version         = var.eks_cluster_version
  vpc_id                  = module.vpc.vpc_id
  private_subnet_ids      = module.vpc.private_subnet_ids
  node_instance_types     = var.eks_node_instance_types
  node_desired_size       = var.eks_node_desired_size
  node_min_size           = var.eks_node_min_size
  node_max_size           = var.eks_node_max_size
}

module "rds" {
  source = "./modules/rds"

  name_prefix               = local.name_prefix
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  eks_node_security_group_id = module.eks.node_security_group_id
  instance_class            = var.db_instance_class
  allocated_storage         = var.db_allocated_storage
  db_name                   = var.db_name
  db_username               = var.db_username
  multi_az                  = var.db_multi_az
}

module "iam" {
  source = "./modules/iam"

  name_prefix               = local.name_prefix
  aws_region                = var.aws_region
  eks_cluster_name          = module.eks.cluster_name
  eks_oidc_provider_arn     = module.eks.oidc_provider_arn
  eks_oidc_provider_url     = module.eks.oidc_provider_url
  rds_secret_arn            = module.rds.db_secret_arn
  ecr_repository_arns       = [module.ecr.backend_repository_arn, module.ecr.frontend_repository_arn]
  github_org                = var.github_org
  github_repo               = var.github_repo
  github_branch             = var.github_branch
}

module "cloudwatch" {
  source = "./modules/cloudwatch"

  name_prefix        = local.name_prefix
  eks_cluster_name   = module.eks.cluster_name
  log_retention_days = var.log_retention_days
}
