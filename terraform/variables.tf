variable "region" {
  description = "AWS region for the Lightsail instance."
  type        = string
  default     = "us-west-2"
}

variable "availability_zone" {
  type    = string
  default = "us-west-2a"
}

variable "instance_name" {
  type    = string
  default = "vaultwarden"
}

variable "bundle_id" {
  description = "Lightsail plan. nano_3_0 = $5/mo, 512 MB, IPv4."
  type        = string
  default     = "nano_3_0"
}

variable "blueprint_id" {
  type    = string
  default = "ubuntu_24_04"
}

variable "zone_name" {
  description = "Route 53 hosted zone."
  type        = string
  default     = "nvo.one"
}

variable "vault_hostname" {
  type    = string
  default = "vault.nvo.one"
}

variable "allowed_ips" {
  description = "IPv4 CIDRs allowed to reach SSH (22). The vault (443) is open to all. Set real values in terraform.tfvars (git-ignored)."
  type        = list(string)
}

variable "snapshot_time_utc" {
  description = "Daily automatic snapshot time, HH:00 UTC."
  type        = string
  default     = "10:00"
}
