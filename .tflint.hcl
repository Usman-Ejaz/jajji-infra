# tflint: a linter for Terraform. "validate" checks the code is legal; tflint checks it's GOOD:
#   • terraform ruleset: unused variables, missing descriptions/types, deprecated syntax
#   • google ruleset:    invalid machine types, regions, disk types... caught before apply
#
# Run locally:  tflint --init && tflint --recursive --config "$(pwd)/.tflint.hcl"

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "google" {
  enabled = true
  version = "0.41.0"
  source  = "github.com/terraform-linters/tflint-ruleset-google"
}
