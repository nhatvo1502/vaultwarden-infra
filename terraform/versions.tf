terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # State is local by default and git-ignored. To keep it in S3 instead,
  # create a bucket and uncomment:
  # backend "s3" {
  #   bucket       = "<your-state-bucket>"
  #   key          = "vaultwarden/terraform.tfstate"
  #   region       = "us-west-2"
  #   use_lockfile = true
  # }
}

provider "aws" {
  region = var.region
}
