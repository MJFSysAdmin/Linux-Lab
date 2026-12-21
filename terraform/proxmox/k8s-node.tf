resource "proxmox_virtual_environment_vm" "k8s01" {
  name        = "K8S01"
  description = "Plus 07 - k3s Control-Plane & Worker Node (Managed by Terraform)"
  tags        = ["plus-07", "sre", "k3s", "terraform"]
  node_name   = "proxmox01"
  vm_id       = 3060

  clone {
    vm_id = 9000
    full  = true
  }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 50
  }
  network_device {
    bridge  = "vmbr1"
    vlan_id = 30
  }

  initialization {
    ip_config {
      ipv4 {
        address = "10.10.30.60/24"
        gateway = "10.10.30.1"
      }
    }
    dns {
      servers = ["10.10.10.10"]
      domain  = "corp.marcelolab.local"
    }
    user_account {
      username = "marce"
      keys     = [var.ssh_public_key]
    }
  }
}

output "k8s01_ipv4" {
  value = "10.10.30.60"
}
