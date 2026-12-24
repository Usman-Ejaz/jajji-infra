variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "zone" {
  description = "A zone is one data centre inside the region. Disks and VMs live in one zone."
  type        = string
}

variable "domain" {
  description = "Apex domain. Subdomains api. and admin. are derived from it."
  type        = string
}

variable "alert_email" {
  type = string
}

# ─── VM size ───────────────────────────────────────────────────────────────
# Scaling up = change machine_type and apply. The VM stops for ~1 minute (allow_stopping_for_update).

variable "machine_type" {
  description = "e2-medium = 2 shared vCPU, 4 GB RAM. Next steps: e2-standard-2 (8 GB), e2-standard-4."
  type        = string
  default     = "e2-medium"
}

variable "boot_image" {
  description = "OS image. Debian 12: long support, small, what Ansible roles target."
  type        = string
  default     = "debian-cloud/debian-12"
}

variable "boot_disk_gb" {
  description = "OS + Docker images. 20 GB is enough; old images are pruned on every deploy."
  type        = number
  default     = 20
}

variable "data_disk_gb" {
  description = "MySQL data + uploads. Can be GROWN later without downtime, never shrunk."
  type        = number
  default     = 30
}

variable "snapshot_retention_days" {
  description = "Daily data-disk snapshots kept this many days."
  type        = number
  default     = 7
}

variable "backup_retention_days" {
  description = "MySQL dumps in the backup bucket are deleted after this many days."
  type        = number
  default     = 30
}

variable "subnet_cidr" {
  description = "Private IP range for the VPC subnet. Any private range that won't clash with later networks."
  type        = string
  default     = "10.20.0.0/24"
}

# Cloudflare's published ranges (https://www.cloudflare.com/ips-v4). Only these may reach
# port 443. They change rarely; when they do, update here AND deploy/Caddyfile in the app repo.
variable "cloudflare_ipv4_ranges" {
  type = list(string)
  default = [
    "173.245.48.0/20", "103.21.244.0/22", "103.22.200.0/22", "103.31.4.0/22",
    "141.101.64.0/18", "108.162.192.0/18", "190.93.240.0/20", "188.114.96.0/20",
    "197.234.240.0/22", "198.41.128.0/17", "162.158.0.0/15", "104.16.0.0/13",
    "104.24.0.0/14", "172.64.0.0/13", "131.0.72.0/22",
  ]
}

variable "enable_uptime_checks" {
  description = "Turn on AFTER go-live (DNS pointing at the VM, app deployed), or alerts fire constantly."
  type        = bool
  default     = false
}
