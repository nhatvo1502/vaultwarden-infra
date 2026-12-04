output "static_ip" {
  value = aws_lightsail_static_ip.vaultwarden.ip_address
}

output "vault_url" {
  value = "https://${var.vault_hostname}"
}
