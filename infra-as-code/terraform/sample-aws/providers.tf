#
# Provider Configuration
#

# Region comes from the AWS_REGION / AWS_DEFAULT_REGION environment variables
# (set from the GitHub secrets of the same name in the workflow).
provider "aws" {
}

# Using these data sources allows the configuration to be
# generic for any region.
data "aws_region" "current" {}

data "aws_availability_zones" "available" {}

# Not required: currently used in conjuction with using
# icanhazip.com to determine local workstation external IP
# to open EC2 Security Group access to the Kubernetes cluster.
# See workstation-external-ip.tf for additional information.
provider "http" {}
