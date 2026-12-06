data "aws_route53_zone" "main" {
  name = var.zone_name
}

resource "aws_lightsail_instance" "vaultwarden" {
  name              = var.instance_name
  availability_zone = var.availability_zone
  blueprint_id      = var.blueprint_id
  bundle_id         = var.bundle_id

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    compose   = trimspace(file("${path.module}/../server/docker-compose.yml"))
    caddyfile = trimspace(file("${path.module}/../server/Caddyfile"))
  })

  add_on {
    type          = "AutoSnapshot"
    snapshot_time = var.snapshot_time_utc
    status        = "Enabled"
  }

  lifecycle {
    # user_data only runs on first boot, and AWS doesn't return it on import.
    # Changing it would rebuild the server, so it is ignored. Update the app
    # on the server itself (see README).
    ignore_changes  = [user_data, key_pair_name]
    prevent_destroy = true
  }
}

resource "aws_lightsail_static_ip" "vaultwarden" {
  name = "${var.instance_name}-ip"
}

resource "aws_lightsail_static_ip_attachment" "vaultwarden" {
  static_ip_name = aws_lightsail_static_ip.vaultwarden.name
  instance_name  = aws_lightsail_instance.vaultwarden.name
}

resource "aws_lightsail_instance_public_ports" "vaultwarden" {
  instance_name = aws_lightsail_instance.vaultwarden.name

  # SSH: allowlisted IPs + Lightsail browser SSH
  port_info {
    protocol          = "tcp"
    from_port         = 22
    to_port           = 22
    cidrs             = var.allowed_ips
    cidr_list_aliases = ["lightsail-connect"]
  }

  # HTTP: open to all so Let's Encrypt can issue/renew. Caddy only redirects to HTTPS.
  port_info {
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }

  # HTTPS: the vault, open to all so friends/family can reach it from anywhere.
  # Protect it with strong master passwords, 2FA and SIGNUPS_ALLOWED=false.
  port_info {
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }
}

resource "aws_route53_record" "vault" {
  zone_id = data.aws_route53_zone.main.zone_id
  name    = var.vault_hostname
  type    = "A"
  ttl     = 300
  records = [aws_lightsail_static_ip.vaultwarden.ip_address]
}
