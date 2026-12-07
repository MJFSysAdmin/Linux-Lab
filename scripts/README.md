# Vaultwarden — lab password manager / Gestor de contraseñas del lab

🇪🇸 Vaultwarden (servidor compatible con Bitwarden) en `LINUX01`, detrás de Caddy con HTTPS. Los clientes Bitwarden exigen HTTPS, por eso Caddy emite el certificado con su CA interna (no hace falta un dominio público). Solo se publica Caddy; Vaultwarden queda dentro de la red de Compose.

🇬🇧 Vaultwarden (Bitwarden-compatible server) on `LINUX01`, behind Caddy with HTTPS. Current Bitwarden clients require HTTPS; Caddy issues the certificate from its own internal CA (no public domain needed). Only Caddy is published; Vaultwarden stays inside the Compose network.

| Item | Value |
|---|---|
| Host | `LINUX01` · `192.168.0.51` (LAN) |
| URL | `https://vault.corp.marcelolab.local` |
| Files on the host | `/opt/vaultwarden` |
| Image | `vaultwarden/server:<VW_VERSION>` (pinned in `.env`, never `latest`) |
| Admin page | **disabled** (no `ADMIN_TOKEN`) |

> ⚠️ The vault holds the keys to the whole lab and **lives on the same machine it protects**. The master password cannot be recovered. Read *Backups* before storing anything.

## 0. Before you start

```bash
# on the Proxmox node
qm snapshot 101 pre-vault --description "Before Docker and Vaultwarden"
# on LINUX01
df -h /        # at the time of writing the root filesystem was ~14.7 GB (42% used)
```

## 1. Name resolution

```powershell
# DC01: lab clients resolve the name through the domain DNS
Add-DnsServerResourceRecordA -ZoneName corp.marcelolab.local -Name vault -IPv4Address 192.168.0.51
Resolve-DnsName vault.corp.marcelolab.local
```

```bash
# Ubuntu workstation (not domain joined): /etc/hosts is read before mDNS, which matters for ".local" names
echo '192.168.0.51 vault.corp.marcelolab.local' | sudo tee -a /etc/hosts
```

## 2. Docker on LINUX01

From the workstation, in the repo folder:

```bash
scp scripts/linux/install-docker-ubuntu.sh labadmin@192.168.0.51:~/
scp -r services/vaultwarden labadmin@192.168.0.51:~/
ssh labadmin@192.168.0.51
sudo ./install-docker-ubuntu.sh
```

The script uses Docker's official apt repository (the one documented for Ubuntu 26.04) and removes conflicting unofficial packages (`docker.io`, ...) only if they are installed.

## 3. Start the stack

```bash
sudo mv ~/vaultwarden /opt/vaultwarden && cd /opt/vaultwarden
sudo cp .env.example .env && sudo chmod 600 .env
sudo nano .env            # check VW_VERSION (latest release) and VAULT_HOST
sudo docker compose up -d
sudo docker compose ps
sudo docker compose logs --tail=30
```

## 4. Trust the internal CA on each client

Caddy creates its CA on first start. The public root certificate is what clients must trust:

```bash
sudo ls /opt/vaultwarden/caddy/data/caddy/pki/authorities/local/
sudo cp /opt/vaultwarden/caddy/data/caddy/pki/authorities/local/root.crt ~/lab-caddy-root.crt
sudo chown labadmin ~/lab-caddy-root.crt
# from the workstation:
scp labadmin@192.168.0.51:~/lab-caddy-root.crt .
```

- **Ubuntu:** `sudo cp lab-caddy-root.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates`. Firefox keeps its own store: Settings → Privacy & Security → View Certificates → Authorities → Import.
- **Windows (as administrator):** `Import-Certificate -FilePath .\lab-caddy-root.crt -CertStoreLocation Cert:\LocalMachine\Root`. For many machines, distribute it with a GPO (Public Key Policies → Trusted Root Certification Authorities).

⚠️ `root.key` sits next to `root.crt`. Whoever gets `caddy/data` can issue certificates that every client trusting this CA will accept. Keep `caddy/` readable by root only, never commit it, and trust this CA only on lab machines.

## 5. First account, then close registration

1. Open `https://vault.corp.marcelolab.local` → *Create account*.
2. Master password: a long passphrase (5–6 random words), **not stored in the vault**. Write it on paper and keep it somewhere safe: there is no reset.
3. Account settings → Security → *Two-step login* → authenticator app (TOTP). Save the **recovery code** offline.
4. Close registration:

```bash
cd /opt/vaultwarden
sudo sed -i 's/^SIGNUPS_ALLOWED=.*/SIGNUPS_ALLOWED=false/' .env
sudo docker compose up -d
```

Check that *Create account* no longer works. Clients (browser extension, desktop, mobile): choose *Self-hosted* and enter the URL; the device needs the DNS name and the CA trust from steps 1 and 4.

## 6. Backups (do this before storing real secrets)

What is in `data/`: the encrypted vault (`db.sqlite3`), the server RSA keys, attachments, sends and `config.json`. The vault content is encrypted client-side, but the backup still deserves care.

```bash
sudo apt install -y sqlite3
cd /opt/vaultwarden && sudo ./backup.sh                      # manual test
echo '15 4 * * * root BACKUP_OWNER=labadmin /opt/vaultwarden/backup.sh >> /var/log/vaultwarden-backup.log 2>&1' | sudo tee /etc/cron.d/vaultwarden-backup
```

Copy them **off the Dell** (the weekly Proxmox backup of VM 101 lives on the same NVMe):

```bash
# from the workstation
rsync -a labadmin@192.168.0.51:/opt/vaultwarden/backups/ ~/vault-backups/
```

Also keep an offline copy of the vault itself: web vault → Tools → Export vault → `.json (Encrypted)` with its own password, stored on the workstation and on a USB drive.

**Restore** (test it once with a throw-away copy, not for the first time during an emergency):

```bash
cd /opt/vaultwarden
sudo docker compose down
sudo mv data data.old && sudo mkdir data
sudo tar -xzf backups/vaultwarden-YYYYMMDD-HHMMSS.tar.gz -C data
sudo docker compose up -d
```

Bitwarden clients usually keep a local cache of the vault, which can help when the server is down; this was not verified here. Check it once with the VM stopped.

## 7. Updates

Vaultwarden must be kept current: new Bitwarden client versions require matching server releases, and security fixes have been published for organizations (e.g. 1.35.x). Subscribe to the GitHub releases.

```bash
cd /opt/vaultwarden
sudo ./backup.sh
sudo nano .env                      # bump VW_VERSION
sudo docker compose pull && sudo docker compose up -d
```

## 8. What goes into the vault

One item per account, named `system – account`, in folders. Never paste these values into chats, documents or this repository.

| Folder | Items |
|---|---|
| Infra | Proxmox `root` (web and SSH) · home router admin · Wi-Fi |
| AD-Admin | `Administrator` (DC01) · DSRM · `marcef` (Domain Admin) · `svc-dhcp` |
| AD-Users | the test users' shared password · `hr.user1` … |
| Endpoints | `localadmin` on WIN11-01 and its 3 security-question answers · local account of the 5420 |
| Linux | `labadmin` on LINUX01 · SSH key passphrase (`id_ed25519`) |
| Dev | GitHub (and tokens) · Microsoft 365 developer tenant |

Use the generator for service accounts (unique, random, long); people-facing accounts can use passphrases.

## Known limits

- LAN only: do **not** forward ports on the router. Docker-published ports bypass `ufw` (Docker documents this), so reachability from the LAN is controlled by TLS, the closed registration, the master password and 2FA, not by the firewall.
- If the Dell is off, the vault is unreachable: keep the offline copies from step 6.
- `LINUX01` still allows SSH password login.
- Not yet run on the real `LINUX01`: files validated for syntax (YAML, Bash) and the backup/restore logic was tested with a simulated `sqlite3`. Docker, Caddy and Vaultwarden themselves were not executed.
