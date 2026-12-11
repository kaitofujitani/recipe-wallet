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

# RDS を消しているあいだ（db_enabled = false）は空の文字列
output "rds_identifier" {
  value = try(aws_db_instance.main[0].identifier, "")
}

output "rds_address" {
  value = try(aws_db_instance.main[0].address, "")
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}
