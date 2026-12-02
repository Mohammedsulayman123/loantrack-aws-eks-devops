output "alb_controller_role_arn" {
  value = aws_iam_role.alb_controller.arn
}

output "external_secrets_role_arn" {
  value = aws_iam_role.external_secrets.arn
}

output "cloudwatch_agent_role_arn" {
  value = aws_iam_role.cloudwatch_agent.arn
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_actions.arn
}
