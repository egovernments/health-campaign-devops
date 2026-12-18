#
# Variables Configuration. Check for REPLACE to substitute custom values. Check the description of each
# tag for more information
#

variable "cluster_name" {
  description = "Name of the Kubernetes cluster"
  default = <cluster_name> #REPLACE
}

variable "vpc_cidr_block" {
  description = "CIDR block"
  default = "192.168.0.0/16"
}


variable "network_availability_zones" {
  type        = list(string)
  description = "Configure availability zones configuration for VPC. Leave as default for India. Recommendation is to have subnets in at least two availability zones"
  default = [] # empty = first two availability zones of the region (ap-south-1a, ap-south-1b in ap-south-1)
}

variable "availability_zones" {
  type        = list(string)
  description = "Amazon EKS runs and scales the Kubernetes control plane across multiple AWS Availability Zones to ensure high availability. Specify a comma separated list to have a cluster spanning multiple zones. Note that this will have cost implications"
  default = [] # empty = second zone of network_availability_zones (ap-south-1b in ap-south-1)
}

variable "kubernetes_version" {
  description = "kubernetes version"
  default = "1.34"
}

variable "instance_types" {
  description = "Arry of instance types for SPOT instances"
  default = ["r5ad.xlarge", "m5ad.xlarge"]
  
}

variable "min_worker_nodes" {
  description = "eGov recommended below worker node counts as default for min nodes"
  default = "1" #REPLACE IF NEEDED
}

variable "desired_worker_nodes" {
  description = "eGov recommended below worker node counts as default for desired nodes"
  default = "3" #REPLACE IF NEEDED
}

variable "max_worker_nodes" {
  description = "eGov recommended below worker node counts as default for max nodes"
  default = "5" #REPLACE IF NEEDED
}


variable "db_name" {
  description = "RDS DB name. Make sure there are no hyphens or other special characters in the DB name. Else, DB creation will fail"
  default = <db_name> #REPLACE
}

variable "db_username" {
  description = "RDS database user name"
  default = <db_username> #REPLACE
}

#DO NOT fill in here. This will be asked at runtime
variable "db_password" {}

variable "enable_karpenter" {
  description = "Enable the karpenter."
  type        = bool
  default     = false
}




