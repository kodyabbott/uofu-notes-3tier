# Bootstrap

One-time, run by an administrator with local credentials. Creates what the
GitHub Actions pipeline needs before it can run Terraform for the root module:

- the S3 bucket that holds the root module's state (versioned, encrypted, private);
- the GitHub OIDC identity provider for this AWS account;
- an IAM role that only this repository's `main` branch and pull requests can
  assume, with the permissions the root module needs.

```bash
cd bootstrap
terraform init
terraform apply
terraform output
```

Then in the repository settings (or with `gh`):

- secret `AWS_DEPLOY_ROLE_ARN`: the `deploy_role_arn` output
- secret `ADMIN_CIDR`: your public IP as a /32
- variable `SSH_PUBLIC_KEY`: contents of your public key
- variable `AMI_ID`: the image to pin, or leave unset to use Canonical's current build

State for this bootstrap module is local and git-ignored; it manages three
long-lived resources and is not expected to change.
