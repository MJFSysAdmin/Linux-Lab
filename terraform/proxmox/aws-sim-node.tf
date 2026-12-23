resource "proxmox_virtual_environment_vm" "aws_sim01" {
  name        = "AWS-SIM01"
  description = "Lab ++ - AWS LocalStack Hybrid Cloud Simulator (Managed by Terraform)"
  tags        = ["lab-plusplus", "aws", "localstack", "terraform"]
  node_name   = "proxmox01"
  vm_id       = 3070

  clone {
    vm_id = 9000
    full  = true
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 40
  }

  network_device {
    bridge  = "vmbr1"
    vlan_id = 30
  }

  initialization {
    ip_config {
      ipv4 {
        address = "10.10.30.70/24"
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

output "aws_sim01_ipv4" {
  value = "10.10.30.70"
}
