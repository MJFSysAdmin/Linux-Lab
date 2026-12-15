# Ubuntu Workstation Active Directory Integration (realmd + sssd)

## Overview / Resumen
Integration of the Linux management workstation (Dell Latitude 5440) into the corporate Active Directory domain corp.marcelolab.local (DC01 at 10.10.10.10) using realmd and sssd, preserving the local administrator account (marce with sudo) and enabling automatic background Kerberos ticket management.

## 1. Connectivity & Pre-checks
- DNS: dig @10.10.10.10 corp.marcelolab.local -> 10.10.10.10 (authoritative, 7 msec)
- Ports: nc -zv 10.10.10.10 389 636 88 (LDAP, LDAPS, Kerberos open)
- Kerberos: kinit adm-marcef@CORP.MARCELOLAB.LOCAL -> valid TGT issued

## 2. Domain Join
Joined via GNOME Settings (Settings -> Users -> Add User -> Enterprise), using realmd + sssd under the hood.
- configured: kerberos-member
- client-software: sssd
- login-formats: %U@corp.marcelolab.local

## 3. Identity & Automatic Kerberos SSO
- id adm-marcef@corp.marcelolab.local -> UID 44401120, GID 44400513 (domain users), groups include domain admins
- su - adm-marcef@corp.marcelolab.local auto-created /home/adm-marcef@corp.marcelolab.local via mkhomedir
- klist confirmed automatic background TGT in FILE:/tmp/krb5cc_44401120_* (10h renewable)

## 4. Security Posture
- Local admin marce preserved with full sudo privileges
- Least privilege: adm-marcef@corp.marcelolab.local has NO sudo rights on the Latitude
- GUI Login available via GDM (Not listed? -> adm-marcef@corp.marcelolab.local)
