output "filestore_bucket_name" {
  value = aws_s3_bucket.filestore.bucket
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "private_subnets" {
  value = module.network.private_subnets
}

output "public_subnets" {
  value = module.network.public_subnets
}


output "cluster_endpoint" {
  description = "Endpoint for EKS control plane."
  value       = module.eks.cluster_endpoint
}

output "db_instance_endpoint" {
  # Host name only (RDS "address"). The RDS "endpoint" is host:5432, which breaks services
  # that take DB_HOST and DB_PORT separately (airflow-trigger-service, pdf-service).
  value = module.db.rds_postgres_address
}


output "db_instance_name" {
  description = "The database name"
  value       = module.db.db_instance_name
}

output "db_instance_username" {
  description = "The master username for the database"
  value       = module.db.db_instance_username
  sensitive   = true
}

output "db_instance_port" {
  description = "The database port"
  value       = module.db.db_instance_port
}

