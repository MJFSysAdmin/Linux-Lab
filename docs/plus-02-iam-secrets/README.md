# Stage Plus-02: Centralized IAM (Keycloak) & Secrets Management (HashiCorp Vault)

## 1. Objective

Deploy a centralized IAM and Secrets Management stack on **IAM01 (`10.10.30.30`, VLAN 30)**:
* **SSO & Identity Federation:** Keycloak backed by PostgreSQL 16, federated against Active Directory on **DC01 (`10.10.10.10`)**.
* **Secrets Management:** HashiCorp Vault with KV-v2 secrets engine (`secret/`) and file-based audit logging.
* **TLS Termination:** Nginx reverse proxy serving HTTPS endpoints with a self-signed SAN certificate.

## 2. Architecture & DNS Records

Internal DNS A-records registered on **DC01** (`corp.marcelolab.local`):

| FQDN | IP Address | Service | Backend |
| :--- | :--- | :--- | :--- |
| `iam01.corp.marcelolab.local` | `10.10.30.30` | Host / Nginx Proxy | Port `443/tcp` |
| `sso.corp.marcelolab.local` | `10.10.30.30` | Keycloak (IAM / SSO) | `iam-keycloak` + `iam-postgres` |
| `vault.corp.marcelolab.local` | `10.10.30.30` | HashiCorp Vault | `iam-vault` (`127.0.0.1:8200`) |

## 3. HashiCorp Vault Verification

* Initialized (`Shamir 1/1`) and unsealed.
* KV-v2 secrets engine enabled at `secret/`.
* Audit logging enabled at `/vault/data/audit.log`.
* Initial secret stored at `secret/infra/pfsense-snmp` (version `1`, `created_time: 2026-12-11T18:11:14.416460182Z`, `host: 10.10.10.1`, `community: marcelolab_ro`).

## 4. Active Directory (`DC01`) LDAP Federation in Keycloak

### Troubleshooting: `LDAP: error code 8` (Windows Server 2025)
Initial authentication testing against `ldap://10.10.10.10:389` failed with `error code 8` (server requires integrity checking when SSL/TLS is not active).
* **Lab Resolution:** Set `LDAPServerIntegrity = 1` in registry, configured **Default Domain Controllers Policy** (`LDAP server signing requirements` = `None` and disabled the Windows Server 2025 enforcement policy), ran `gpupdate /force`, and restarted `NTDS`.
* **Production Note:** Keep `LDAPServerIntegrity = 2` and deploy AD CS / TLS certificates on `DC01` for LDAPS (`636/tcp`).

### Final LDAP Provider Parameters
* **Vendor:** `Active Directory`
* **Connection URL:** `ldap://10.10.10.10:389`
* **Bind DN:** `Administrator@corp.marcelolab.local`
* **Edit mode:** `READ_ONLY`
* **Users DN:** `CN=Users,DC=corp,DC=marcelolab,DC=local`
* **Username / RDN / UUID attributes:** `sAMAccountName` / `cn` / `objectGUID`
* **Referral:** `ignore`

### Empirical Verification Evidence
* **Sync Result:** `Sync of users finished successfully. 3 users added, 0 users updated, 0 users removed, 0 users failed.`
* **Synced Accounts:** `administrator` (enabled), `guest` (`Disabled`), `krbtgt` (`Disabled`), alongside local `admin`.

#### Keycloak LDAP Configuration
![Keycloak LDAP Config](assets/01-KeyCloak-ldap-config.png)

#### Synchronized Active Directory Users
![Keycloak AD Users](assets/02-keycloak-ad-users.png)

## 5. Zabbix Monitoring Integration (`MON01`)

Both **`FW01`** and **`IAM01`** are actively monitored from **`MON01` (`10.10.10.20`)**:

* **`FW01 - pfSense Perimeter Firewall` (`10.10.10.1:161`):** Monitored via **SNMPv2c** using community `marcelolab_ro` stored in HashiCorp Vault (`secret/infra/pfsense-snmp`).
* **`IAM01` (`10.10.30.30:10050`):** Monitored via **`zabbix-agent2`** (`ZBX` green status).

#### Zabbix Host Availability (`FW01` & `IAM01`)
![Zabbix Monitoring FW01 and IAM01](assets/03-IAM01-FW01-Zabbix.png)
