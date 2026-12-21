variable "proxmox_endpoint" {
  type    = string
  default = "https://192.168.0.50:8006/"
}

variable "proxmox_api_token" {
  type      = string
  sensitive = true
}

variable "ssh_public_key" {
  type = string
}
