# vaultwarden-infra

Self-hosted [Vaultwarden](https://github.com/dani-garcia/vaultwarden) for the family at **https://vault.nvo.one**, on one AWS Lightsail instance (us-west-2, $5/month plan) behind Caddy, reachable only from allowlisted IPs.

| Resource | Terraform address |
| --- | --- |
| Lightsail instance `vaultwarden` (Ubuntu 24.04, nano_3_0, daily auto snapshots) | `aws_lightsail_instance.vaultwarden` |
| Static IP `vaultwarden-ip` | `aws_lightsail_static_ip.vaultwarden` |
| Firewall: 22 + 443 allowlist only, 80 open (redirect + certificate renewal) | `aws_lightsail_instance_public_ports.vaultwarden` |
| Route 53 A record `vault.nvo.one` | `aws_route53_record.vault` |

## Architecture

```mermaid
flowchart LR
  family["Family devices<br/>browser extension, apps<br/>(allowlisted IPs)"]
  le["Let's Encrypt"]
  subgraph aws["AWS us-west-2"]
    r53["Route 53<br/>vault.nvo.one A record"]
    fw["Lightsail static IP + firewall<br/>443, 22: allowlist only<br/>80: open, redirect only"]
    subgraph inst["Lightsail instance (Ubuntu 24.04, 512 MB, $5/mo)"]
      caddy["Caddy<br/>HTTPS, reverse proxy"]
      vw["Vaultwarden<br/>API + web vault"]
      db[("SQLite<br/>vw-data/")]
    end
    snap["Daily snapshots<br/>10:00 UTC, 7 kept"]
  end
  family -- "443" --> fw
  le -- "80" --> fw
  r53 -. resolves to .-> fw
  fw --> caddy --> vw --> db
  inst --> snap
```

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

## Admin page (/admin)

Lists all users, lets you delete/deactivate accounts, and shows server settings. It's only reachable from allowlisted IPs, like the rest of the vault.

The token is stored as an Argon2 hash in `~/vaultwarden/.env` on the server (never in this repo). To set or change it, in the server terminal:

```bash
cd ~/vaultwarden
docker exec -it vaultwarden /vaultwarden hash 2>&1 | tee /tmp/h.txt   # type the admin password twice
grep -o "ADMIN_TOKEN='.*'" /tmp/h.txt > .env && rm /tmp/h.txt && chmod 600 .env
docker compose up -d
```

Then open https://vault.nvo.one/admin and log in with the password you typed (not the hash). Note: if you click "Save" in the admin settings, Vaultwarden writes `vw-data/config.json`, which overrides these environment variables.

## Email (Gmail SMTP)

Used for invites, new-device alerts and password hints. Settings are in `server/docker-compose.yml`; the Gmail address and app password live only in `~/vaultwarden/.env` on the server. To set or change them:

```bash
cd ~/vaultwarden
read -p "Gmail address: " G; read -s -p "Gmail app password: " P; echo
sed -i '/^SMTP_/d' .env 2>/dev/null
printf "SMTP_HOST='smtp.gmail.com'\nSMTP_FROM='%s'\nSMTP_USERNAME='%s'\nSMTP_PASSWORD='%s'\n" "$G" "$G" "${P// /}" >> .env
chmod 600 .env && unset P && docker compose up -d
```

Create the app password at https://myaccount.google.com/apppasswords (needs 2-Step Verification). Lightsail blocks port 25, so this uses 587 with STARTTLS.

## Secrets

Nothing secret lives in this repo. `.gitignore` excludes Terraform state, `terraform.tfvars` (your IPs), the server's `.env` (admin token hash), and the server's data folders (vault database, RSA keys, TLS certs). Terraform state is local; see `versions.tf` to move it to S3.

## Backups

Lightsail takes a snapshot every day at 10:00 UTC (2 AM Pacific) and keeps the last 7. Also export the vault monthly from the web vault (Tools > Export, encrypted JSON) and keep it offline.
