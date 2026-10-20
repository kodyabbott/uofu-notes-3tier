# Bootstrap

One-time, run by an administrator with local credentials. Creates what the
GitHub Actions pipeline needs before it can run Terraform for the root module:

- the S3 bucket that holds the root module's state (versioned, encrypted, private);
- the GitHub OIDC identity provider for this AWS account;
- an IAM role that only this repository's `main` branch can assume, with the
  permissions the root module needs. Pull requests never get credentials.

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

The role's IAM rights are limited by name to the root module's two runtime
roles and profiles. That bounds what Terraform touches; it is not a
least-privilege boundary, since `ec2:*` and the right to write policies on
those roles remain powerful. Treat `main` and the repository's admins as
trusted.

State for this bootstrap module is local and git-ignored; it manages the
state bucket, the OIDC provider and the deploy role, and is not expected to change.
