# Values for the production stack. No secrets here.

project_id  = "jajji-autos"
region      = "me-central1"   # Doha
zone        = "me-central1-a" # if e2-medium isn't offered here, try -b or -c
domain      = "jajjiautos.pk"
alert_email = "support.jajji.autos@gmail.com"

machine_type = "e2-medium"
data_disk_gb = 30

# Flip to true once the site is live and Cloudflare DNS points at the VM.
enable_uptime_checks = false
