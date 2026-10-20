# State for the root module. The bucket is created by bootstrap/.
# Running in another account? Point these at your own bucket.
bucket       = "notes-tfstate-354458181052"
key          = "notes/terraform.tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true
