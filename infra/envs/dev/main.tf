terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.0"
    }
  }

  backend "s3" {
    bucket       = "michelle-coffee-shop-001"
    key          = "envs/dev/terraform.tfstate"
    region       = "ap-southeast-2"
    use_lockfile = true
    encrypt      = true
  }
}

provider "aws" {
  region = var.region
}

module "vpc" {
  source   = "../../modules/vpc"
  name     = var.env_name
  vpc_cidr = var.vpc_cidr
}

data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

module "ec2" {
  source                 = "../../modules/ec2"
  name                   = var.env_name
  vpc_id                 = module.vpc.vpc_id
  subnet_id              = module.vpc.public_subnet_ids[0]
  instance_profile_name  = module.iam.instance_profile_name
  instance_type          = var.instance_type
  allowed_http_cidrs     = ["${chomp(data.http.my_ip.response_body)}/32"]
  enable_monitoring      = true
  grafana_admin_password = var.grafana_admin_password
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "ec2_instance_id" {
  value = module.ec2.instance_id
}

output "ec2_public_ip" {
  value = module.ec2.public_ip
}

module "dynamodb" {
  source = "../../modules/dynamodb"
  name   = var.env_name
}

module "iam" {
  source                 = "../../modules/iam"
  name                   = var.env_name
  enable_dynamodb_access = true                      # literal - known at plan time
  dynamodb_table_arn     = module.dynamodb.table_arn #computed - only used inside the policy
}

output "orders_table" {
  value = module.dynamodb.table_name
}

module "alarms" {
  source      = "../../modules/alarms"
  name        = var.env_name
  instance_id = module.ec2.instance_id
  alert_email = var.alert_email
}