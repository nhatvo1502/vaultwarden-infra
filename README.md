# vaultwarden-infra

Self-hosted [Vaultwarden](https://github.com/dani-garcia/vaultwarden) for the family at **https://vault.nvo.one**, on one AWS Lightsail instance (us-west-2, $5/month plan) behind Caddy, reachable only from allowlisted IPs.

| Resource | Terraform address |
| --- | --- |
| Lightsail instance `vaultwarden` (Ubuntu 24.04, nano_3_0, daily auto snapshots) | `aws_lightsail_instance.vaultwarden` |
| Static IP `vaultwarden-ip` | `aws_lightsail_static_ip.vaultwarden` |
| Firewall: 22 + 443 allowlist only, 80 open (redirect + certificate renewal) | `aws_lightsail_instance_public_ports.vaultwarden` |
| Route 53 A record `vault.nvo.one` | `aws_route53_record.vault` |

```
terraform/   AWS infrastructure
server/      docker-compose.yml + Caddyfile that run on the instance (/home/ubuntu/vaultwarden)
```

## First run (adopting the existing setup)

The resources were created by hand on 2026-12-04. `imports.tf` adopts them, so nothing gets rebuilt.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # put your real IPs in it
terraform init
terraform plan
```

The plan should show 4 imports, 1 resource to add (the firewall, which has no import and is rewritten with the same rules) and **0 to destroy**. If it says anything will be destroyed or replaced, stop and check. `prevent_destroy` on the instance blocks accidental deletion.

Then `terraform apply`.

## Common changes

- **Add or change an allowed IP:** edit `allowed_ips` in `terraform.tfvars`, then `terraform apply`.
- **Change the app config** (e.g. turn off signups): edit `server/docker-compose.yml`, commit, then copy it to the server and restart:
  ```bash
  scp server/docker-compose.yml ubuntu@vault.nvo.one:~/vaultwarden/
  ssh ubuntu@vault.nvo.one 'cd ~/vaultwarden && docker compose up -d'
  ```
  (Or paste it in via the Lightsail browser SSH.) The instance's `user_data` only runs on first boot and is ignored by Terraform, so changing these files never rebuilds the server.
- **Update Vaultwarden and Caddy** (monthly): `ssh ubuntu@vault.nvo.one 'cd ~/vaultwarden && docker compose pull && docker compose up -d'`

## Secrets

Nothing secret lives in this repo. `.gitignore` excludes Terraform state, `terraform.tfvars` (your IPs), and the server's data folders (vault database, RSA keys, TLS certs). Terraform state is local; see `versions.tf` to move it to S3.

## Backups

Lightsail takes a snapshot every day at 10:00 UTC (2 AM Pacific) and keeps the last 7. Also export the vault monthly from the web vault (Tools > Export, encrypted JSON) and keep it offline.
