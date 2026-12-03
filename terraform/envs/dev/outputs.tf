output "cluster_name" {
  value = module.eks.cluster_name
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "github_ci_role_arn" {
  description = "Put this in the GitHub repository variable AWS_CI_ROLE_ARN"
  value       = aws_iam_role.github_ci.arn
}

output "app_irsa_role_arn" {
  description = "Put this in helm/aws-devops-app/values-dev.yaml (serviceAccount.roleArn)"
  value       = module.app_irsa.iam_role_arn
}

output "rds_endpoint" {
  value = aws_db_instance.app.address
}

output "db_secret_arn" {
  description = "Secrets Manager secret that RDS manages for the master user"
  value       = aws_db_instance.app.master_user_secret[0].secret_arn
}

output "alerts_topic_arn" {
  value = aws_sns_topic.alerts.arn
}
