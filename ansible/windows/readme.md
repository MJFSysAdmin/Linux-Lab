# PSRP sobre OpenSSH (Linux a Windows Server) / PSRP over OpenSSH (Linux to Windows Server)

## Español
Guía operativa para conectar estaciones de trabajo Linux (Ubuntu/Debian) hacia Domain Controllers o servidores Windows utilizando `New-PSSession` y `Enter-PSSession` nativos sobre SSH.

### 1. Requisitos en el cliente Linux
Instalar PowerShell 7 desde el repositorio oficial `.deb` de Microsoft (evitar `snap`, ya que su confinamiento bloquea el acceso a `/tmp/krb5cc_*` y a `/usr/bin/ssh`):

```bash
sudo apt-get update && sudo apt-get install -y wget apt-transport-https software-properties-common
source /etc/os-release
wget -q "[https://packages.microsoft.com/config/ubuntu/$VERSION_ID/packages-microsoft-prod.deb](https://packages.microsoft.com/config/ubuntu/$VERSION_ID/packages-microsoft-prod.deb)"
sudo dpkg -i packages-microsoft-prod.deb && rm packages-microsoft-prod.deb
sudo apt-get update && sudo apt-get install -y powershell
