resource "aws_cloudwatch_log_group" "application" {
  name              = "/aws/eks/${var.eks_cluster_name}/application"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${var.name_prefix}-app-logs"
  }
}

resource "aws_sns_topic" "alerts" {
  name = "${var.name_prefix}-alerts"
}

resource "aws_cloudwatch_log_metric_filter" "backend_errors" {
  name           = "${var.name_prefix}-backend-errors"
  pattern        = "?ERROR ?CRITICAL ?\"500 Internal Server Error\""
  log_group_name = aws_cloudwatch_log_group.application.name

  metric_transformation {
    name      = "BackendErrorCount"
    namespace = "LoanTrack/${var.name_prefix}"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "backend_high_errors" {
  alarm_name          = "${var.name_prefix}-backend-high-errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "BackendErrorCount"
  namespace           = "LoanTrack/${var.name_prefix}"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Triggers when 5+ backend errors occur within 5 minutes"
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
}
