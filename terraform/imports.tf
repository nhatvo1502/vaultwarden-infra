# Adopt the resources that were created by hand on 2026-12-04, so Terraform
# manages them without recreating anything. Safe to keep after the first apply.

import {
  to = aws_lightsail_instance.vaultwarden
  id = "vaultwarden"
}

import {
  to = aws_lightsail_static_ip.vaultwarden
  id = "vaultwarden-ip"
}

import {
  to = aws_lightsail_static_ip_attachment.vaultwarden
  id = "vaultwarden-ip"
}

import {
  to = aws_route53_record.vault
  id = "Z09423492DAVJZ4Y4OJR2_vault.nvo.one_A"
}

# aws_lightsail_instance_public_ports has no import; the first apply rewrites
# the same firewall rules in place.
