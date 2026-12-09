# vaultwarden-infra

Self-hosted [Vaultwarden](https://github.com/dani-garcia/vaultwarden) (a lightweight, Bitwarden-compatible password manager server) for the family at **https://vault.nvo.one**. It runs on one AWS Lightsail instance (us-west-2, $5/month plan) behind Caddy, and everything about it is tracked as code here.

## Project summary

- **Goal:** a private password manager for 4-5 family members (plus a friend abroad), as cheap as possible, usable from the official Bitwarden apps and browser extensions.
- **Why Vaultwarden:** it needs about 50-100 MB of RAM and includes organizations and sharing for free, so it fits the smallest Lightsail plan. Official self-hosted Bitwarden needs ~2 GB+ RAM (MSSQL) or a paid Families license for sharing.
- **Cost:** about $5/month (Lightsail instance with static IPv4, snapshots, Route 53 hosted zone).
- **Infra as code:** the AWS pieces were built by hand on 2026-12-04 and are adopted into Terraform with `imports.tf`; the app config lives in `server/`. No secrets or real IPs are committed.

## Status (2026-12-09)

| Item | State |
| --- | --- |
| Vault live at https://vault.nvo.one | Done (2026-12-04) |
| HTTPS (443) | Open to the internet since 2026-12-05 so family abroad can reach it. Changed in the Lightsail console; [PR #1](https://github.com/nhatvo1502/vaultwarden-infra/pull/1) brings Terraform in line |
| SSH (22) | Allowlisted IPs + Lightsail browser SSH only |
| Daily snapshots | On, 10:00 UTC, 7 kept |
| Terraform | Written, not yet planned/applied (expect 4 imports, 1 add, 0 destroy) |
| Admin page and Gmail SMTP | Drafted on the `admin-token` / `smtp` branches, not merged yet |
| Signups | Still open while family registers |

**Next steps**

1. Family members create their accounts.
2. Turn off signups (`SIGNUPS_ALLOWED: "false"`), then invite anyone else through the organization.
3. Create the family organization and shared collections.
4. Merge PR #1 and the admin/SMTP work, then run `terraform plan` / `apply`.
5. Later, maybe: put the vault behind Tailscale instead of the open internet (separate project).

## Resources

| Resource | Terraform address |
| --- | --- |
| Lightsail instance `vaultwarden` (Ubuntu 24.04, nano_3_0, daily auto snapshots) | `aws_lightsail_instance.vaultwarden` |
| Static IP `vaultwarden-ip` | `aws_lightsail_static_ip.vaultwarden` |
| Firewall: 22 allowlist only, 80 open (redirect + certificate renewal); 443 see Status | `aws_lightsail_instance_public_ports.vaultwarden` |
| Route 53 A record `vault.nvo.one` | `aws_route53_record.vault` |

## Architecture

```mermaid
flowchart LR
  family["Family devices<br/>browser extension, apps<br/>(anywhere, HTTPS)"]
  le["Let's Encrypt"]
  subgraph aws["AWS us-west-2"]
    r53["Route 53<br/>vault.nvo.one A record"]
    fw["Lightsail static IP + firewall<br/>443: open (HTTPS)<br/>22: allowlist only<br/>80: open, redirect only"]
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

## Secrets

Nothing secret lives in this repo. `.gitignore` excludes Terraform state, `terraform.tfvars` (your IPs), and the server's data folders (vault database, RSA keys, TLS certs). Terraform state is local; see `versions.tf` to move it to S3.

## Backups

Lightsail takes a snapshot every day at 10:00 UTC (2 AM Pacific) and keeps the last 7. Also export the vault monthly from the web vault (Tools > Export, encrypted JSON) and keep it offline.
