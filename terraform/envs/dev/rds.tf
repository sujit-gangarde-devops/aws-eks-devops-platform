# MySQL on RDS in the database subnets. RDS creates and rotates the master
# password in AWS Secrets Manager (manage_master_user_password), so no password
# exists in Terraform code, state outputs or Kubernetes manifests.

resource "aws_security_group" "rds" {
  name        = "${local.name}-rds"
  description = "MySQL access from EKS nodes only"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_nodes" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = module.eks.node_security_group_id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
  description                  = "MySQL from EKS worker nodes"
}

resource "aws_db_instance" "app" {
  identifier     = "${local.name}-mysql"
  engine         = "mysql"
  engine_version = "8.0"
  instance_class = var.db_instance_class

  allocated_storage     = 20
  max_allocated_storage = 50
  storage_encrypted     = true

  db_name                     = "appdb"
  username                    = "appadmin"
  manage_master_user_password = true

  db_subnet_group_name   = module.vpc.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false

  # dev only: skip_final_snapshot and no deletion protection allow terraform destroy
  backup_retention_period = 7
  skip_final_snapshot     = true
  deletion_protection     = false
}
