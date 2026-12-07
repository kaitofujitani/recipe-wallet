# scripts/ のスクリプトや、公開の手順で使う値（terraform -chdir=infra output で見られる）

output "url" {
  description = "公開した画面の URL"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.main.id
}

output "ec2_instance_id" {
  value = aws_instance.app.id
}

output "rds_identifier" {
  value = aws_db_instance.main.identifier
}

output "rds_address" {
  value = aws_db_instance.main.address
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}
