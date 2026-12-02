# ==============================================================================
# Remote Terraform State Configuration (S3 + DynamoDB Locking)
# ==============================================================================
# Before running `terraform init`, create the S3 bucket and DynamoDB table
# (or pass values via `-backend-config` per environment).
#
# Example bootstrap commands:
#   aws s3api create-bucket --bucket loantrack-tfstate-<account-id> --region us-east-1
#   aws s3api put-bucket-versioning --bucket loantrack-tfstate-<account-id> \
#     --versioning-configuration Status=Enabled
#   aws s3api put-bucket-encryption --bucket loantrack-tfstate-<account-id> \
#     --server-side-encryption-configuration \
#     '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
#   aws dynamodb create-table --table-name loantrack-tfstate-lock \
#     --attribute-definitions AttributeName=LockID,AttributeType=S \
#     --key-schema AttributeName=LockID,KeyType=HASH \
#     --billing-mode PAY_PER_REQUEST
# ==============================================================================

terraform {
  backend "s3" {
    # Override these per environment using:
    #   terraform init -backend-config="bucket=<your-state-bucket>" \
    #                  -backend-config="key=loantrack/dev/terraform.tfstate" \
    #                  -backend-config="region=us-east-1" \
    #                  -backend-config="dynamodb_table=loantrack-tfstate-lock"
    encrypt = true
  }
}
