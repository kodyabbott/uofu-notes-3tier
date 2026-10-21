# Roadmap

Proposed improvements to take this configuration from a working challenge
deployment to a service a team can run in production. Nothing on this page is
implemented. Current behavior is in the [implementation reference](architecture.md)
and procedures are in [operations](operations.md). Every item still needs the
planning, review, and operation authorization described in
[CONTRIBUTING](../CONTRIBUTING.md). Current-state notes were checked against the
repository, and GitHub settings against the GitHub API, on October 20, 2026.

The domain tables keep the [README](../README.md) target architecture and leave
`app/` unchanged. Two later sections hold the rest:
[Requires an application change](#requires-an-application-change) and
[Beyond the target architecture](#beyond-the-target-architecture). Both are out of
scope for the challenge, and each item there needs an explicit decision.

| Priority | Meaning |
| --- | --- |
| P1 | Before real users or data that matters |
| P2 | Hardening and operability for a maintaining team |
| P3 | Growth and efficiency, when measurements justify it |

IDs are stable so that [Dependencies](#dependencies) and
[Exit criteria](#exit-criteria) can refer to them.

## Security

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| SEC-1 | P1 | Decide who may use the service and enforce it before real data. Within the target, authentication can sit at Nginx (for example an identity-aware proxy); in-app accounts are APP-1. | No authentication: anyone who reaches the URL can read the latest ten notes and add one ([index.php](../app/index.php)). |
| SEC-2 | P1 | Serve HTTPS at the public entry point and redirect HTTP. On the single Nginx server the certificate comes from ACME (for example Let's Encrypt) or an exportable public ACM certificate. Either way, a job must install each renewed certificate; exportable ACM certificates last 198 days and cost extra. | Plain HTTP on port 80 ([Nginx template](../templates/nginx-notes.conf.tftpl)). |
| SEC-3 | P1 | Narrow the deploy role action by action. Use resource ARNs and `aws:RequestTag` or `aws:ResourceTag` conditions where an action supports them, which the Service Authorization Reference lists per action. Keep `Resource: "*"` only where an action supports nothing narrower, with a recorded justification for each such write. Constrain `iam:PassRole`, require a permissions boundary on the runtime roles the deploy role writes, and deny the deploy role changes to that boundary and to the tags its conditions rely on. | `ec2:*`, `elasticloadbalancing:*`, and `autoscaling:*` on `*`. The role can write any inline policy to the app and DB roles and pass them to EC2, an escalation path ([bootstrap/main.tf](../bootstrap/main.tf)). |
| SEC-4 | P1 | Turn on audit and detection: VPC flow logs, a CloudTrail trail with log file validation (unless the organization already provides one), GuardDuty, and Inspector for EC2 vulnerability scanning. Add Security Hub or AWS Config for configuration findings. | No flow logs ([architecture](architecture.md#current-limitations)); none of these services are in the configuration. |
| SEC-5 | P1 | Define a patch cadence: roll the pinned AMI forward on a schedule through an instance refresh and a planned DB replacement, and confirm unattended-upgrades behavior on the 26.04 image. | Pinning `ami_id` prevents surprise replacements and leaves servers on the pinned image until someone changes it ([operations](operations.md#access-and-state)). |
| SEC-6 | P2 | Restrict the database account and listener: grant `notes_app` from the app subnet CIDRs instead of `%`, and bind MariaDB to its private address. | `'notes_app'@'%'` and `bind-address=0.0.0.0`; only the security group limits access ([DB bootstrap](../templates/db-bootstrap.sh.tftpl)). |
| SEC-7 | P2 | Encrypt the load balancer hops: an HTTPS listener on the internal ALB and HTTPS from the ALB to Apache. Database TLS is APP-2. | HTTP from Nginx to the ALB and from the ALB to Apache ([app.tf](../app.tf)). |
| SEC-8 | P2 | Add an SSM interface VPC endpoint (powered by PrivateLink), `com.amazonaws.us-east-1.ssm`, with private DNS and an interface in each app AZ. Allow endpoint HTTPS only from app/DB security groups; restrict its policy to the required parameter read and retain instance-role restrictions. This removes NAT dependence for password retrieval. Package downloads still need outbound access until a golden AMI (IAC-3) or controlled package source replaces them; only then remove general 80/443 egress after checking remaining dependencies. | No VPC endpoints; app/DB read Parameter Store through NAT and allow internet 80/443 for packages and SSM ([security.tf](../security.tf), [network.tf](../network.tf)). |
| SEC-9 | P2 | Automate password rotation in place: update the MariaDB user, then replace `config.ini` atomically (write and rename) on each app server through SSM Run Command, validating each step with a rollback path. `db.php` reads the file on every request, so no restart is needed. An alternating two-account scheme shortens the interruption only with that staging and validation. Run Command needs a registered SSM agent (verify on the 26.04 AMI) and the managed-instance permissions in `AmazonSSMManagedInstanceCore`, which widens the runtime roles and should be reviewed with SEC-3. | The runtime roles can only read the one parameter ([iam.tf](../iam.tf)). Manual rotation needs a DB replacement and an app instance refresh, and can interrupt service ([secrets.tf](../secrets.tf), [operations](operations.md#password-rotation)). |
| SEC-10 | P2 | Use customer-managed KMS keys for EBS, the SSM parameter, and the state bucket. Add a TLS-only bucket policy, access logging, and a lifecycle rule for noncurrent state versions. | EBS and SSM use AWS managed keys; the state bucket uses SSE-S3 (`AES256`) ([bootstrap/main.tf](../bootstrap/main.tf)). |
| SEC-11 | P2 | Harden Nginx: `server_tokens off`, security headers, request rate limiting, a request body limit, and `X-Forwarded-Proto` after SEC-2. | The server block only proxies and sets `Host` and `X-Forwarded-For` ([Nginx template](../templates/nginx-notes.conf.tftpl)). |

## Reliability and data

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| REL-1 | P1 | Schedule database-consistent backups (`mariadb-backup` or a logical dump) to a versioned, encrypted S3 bucket, plus an EBS snapshot schedule (Data Lifecycle Manager or AWS Backup) for volume recovery. Backup frequency follows the agreed RPO; retention follows how far back a recovery may need to reach. | No configured backup policy ([architecture](architecture.md#bootstrap-replacement-and-health)). |
| REL-2 | P1 | Run restore drills in an isolated non-production environment on a schedule, verify rows against recorded hashes, and record the achieved RPO and RTO. Only a passed drill shows that REL-1 works. | No repeatable restore workflow; EBS snapshot restore has not been demonstrated ([operations](operations.md#database-replacement-and-recovery)). |
| REL-3 | P1 | Protect the data volume in a production root: `prevent_destroy` on `aws_ebs_volume.db_data` and a verified backup before any destroy. The challenge root keeps destroy working for Part 5. | Instance replacement retains the volume, and the replacement test passed. A full destroy deletes the volume and the notes ([db.tf](../db.tf)). |
| REL-4 | P2 | Confirm EC2 automatic recovery applies to the web and DB instances, and alarm on status check failures for both. | Both are single instances with no alarms ([web.tf](../web.tf), [db.tf](../db.tf)). |
| REL-5 | P2 | Run one NAT gateway per AZ with a private route table per AZ. | One NAT gateway in the first AZ; if that AZ fails, app servers in the second lose package and SSM access at boot ([network.tf](../network.tf)). |

## Terraform and IaC

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| IAC-1 | P2 | Separate environments: one account per environment (dev, staging, production), each with its own backend configuration and variables. Add `Environment` and `Owner` to `default_tags`. | One `backend.hcl` for one account; tags are `Project` and `ManagedBy` ([backend.hcl](../backend.hcl), [locals.tf](../locals.tf)). |
| IAC-2 | P2 | Move bootstrap state to a remote backend with recorded custody, for example its own key in the state bucket once the bucket exists. | Bootstrap state is local and ignored by Git; losing it orphans the OIDC provider and deploy role ([bootstrap/README.md](../bootstrap/README.md)). |
| IAC-3 | P2 | Build a golden AMI with Packer or EC2 Image Builder (packages, hardening, CloudWatch agent) so first boot only configures. | Every launch installs packages from apt through the NAT gateway ([templates](../templates/)). |
| IAC-4 | P2 | Add `terraform test` cases for variable validation and the rendered launch-template user data size, plus cross-variable checks such as `app_min_size <= app_max_size`. | The 16 KiB user data check is manual ([AGENTS.md](../AGENTS.md)); size variables have no validation ([variables.tf](../variables.tf)). |
| IAC-5 | P3 | Extract a module only where a boundary is reused across the environments from IAC-1 or isolates change, not one module per file. Use `moved` blocks and require a plan showing no working resource destroyed or recreated. | A flat root module with one environment, so no boundary is reused yet. HashiCorp advises moderation and warns against thin wrappers. |
| IAC-6 | P3 | Ship the application as a versioned artifact (an S3 object referenced by hash, or baked into the AMI) instead of inside user data. | `app/` files are base64-encoded into user data, which caps their total size ([app.tf](../app.tf)). |

## Delivery pipeline

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| CD-1 | P1 | Apply only a reviewed saved plan. A plan run uploads the plan file, its commit SHA, and its digest as a short-retention artifact (plans are sensitive). A separately dispatched apply run takes that run ID, verifies the SHA and digest, and applies the file; Terraform rejects it if state changed meanwhile. GitHub environment required reviewers would add an approval step, but GitHub documents them as public-repository only on the Free, Pro, and Team plans. Adding `environment:` also changes the OIDC subject, so the trust policy must change in the same reviewed change. | A dispatch run creates a fresh plan and applies it in the same job with no approval ([workflow](../.github/workflows/terraform.yml), [AGENTS.md](../AGENTS.md)). |
| CD-2 | P1 | Separate a plan role from the apply role. The plan role gets read-only infrastructure access, state read, and `GetObject`, `PutObject`, and `DeleteObject` on the `.tflock` lock object, which S3 native locking needs even for a plan. | One deploy role serves plan, apply, and destroy ([bootstrap/main.tf](../bootstrap/main.tf)). |
| CD-3 | P1 | Protect `main`: branch protection or rulesets, required reviews and status checks, and CODEOWNERS for `*.tf`, `bootstrap/`, and `.github/`. This needs GitHub Pro or a public repository first. | The GitHub API refuses branch protection and rulesets for this private repository on its current plan. |
| CD-4 | P2 | Pin actions to commit SHAs and keep actions and providers current with Dependabot or Renovate. | Actions use major tags such as `actions/checkout@v4`. |
| CD-5 | P2 | Extend the check job: `tflint`, a policy scanner (Checkov or Trivy), `shellcheck` on rendered bootstrap scripts, and `-lockfile=readonly` on init to match CONTRIBUTING. | Format, validate, and the two bootstrap tests; CI init does not enforce the lock file ([workflow](../.github/workflows/terraform.yml)). |
| CD-6 | P2 | Add a post-apply smoke test that fetches `app_url` and `/health.php` and checks target health, failing the run when they do not recover. | The run prints outputs; success means Terraform applied, not that the service works. |
| CD-7 | P2 | Schedule a drift check (`plan -detailed-exitcode`) with the CD-2 plan role and alert on changes. | Plans run only on pushes to `main` and manual dispatch. |

## Observability and operations

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| OBS-1 | P1 | Ship Nginx, Apache, cloud-init, and MariaDB logs to CloudWatch Logs with the CloudWatch agent, with retention set and secrets kept out. | Logs exist only on each instance and are lost when the ASG terminates a server. |
| OBS-2 | P1 | Alarm with notification on unhealthy or missing targets, target 5XX responses, web and DB status checks, DB volume free space, and the ASG sitting at maximum size. | Only the alarms the target-tracking policy creates ([app.tf](../app.tf)). |
| OBS-3 | P2 | Collect memory and disk metrics through the agent, enable ALB access logs, and add an external check of the public URL. | CPU is the only instance metric in use. |
| OBS-4 | P2 | Define SLOs (availability, p95 latency) with a dashboard, and add alarm runbooks to [operations](operations.md). | No stated service targets. |
| OBS-5 | P3 | Set an AWS Budgets alert and cost allocation tags, and add a cost estimate (for example Infracost) to pull requests. | The NAT gateway, ALB, and instances bill hourly while running ([README](../README.md)). |

## Agent-assisted development

[AGENTS.md](../AGENTS.md) already sets the rules: protected paths, one editor per
change, agent agreement kept separate from human review and operation
authorization, and no credentials in commits. The
[planning](../.claude/skills/notes-adversarial-plan/SKILL.md) and
[review](../.claude/skills/notes-adversarial-review/SKILL.md) skills are read-only,
and pull request runs never receive AWS credentials. The gaps are enforcement and
measurement. Add agents or orchestration only when a measured gap calls for it.

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| AI-1 | P1 | Keep agent sessions away from deploy credentials: no AWS credentials by default, a read-only role when a review needs live inventory, and apply only through the pipeline (CD-1). | Contributors select their own authorized profile; nothing separates an agent session's access from its operator's ([AGENTS.md](../AGENTS.md)). |
| AI-2 | P2 | Enforce the boundaries below the instruction layer. Run agents in an OS or filesystem sandbox or an isolated checkout with restricted credentials, since command deny rules can be bypassed through another program. Also deny agent writes to `NOTES.md`, `diagram/`, `evidence/`, and `app/` and the `terraform apply`, `destroy`, and `state` subcommands in agent permission settings, and add a CI check that flags changes under those paths for human review. | The boundaries are written instructions ([AGENTS.md](../AGENTS.md), [CONTRIBUTING](../CONTRIBUTING.md)). |
| AI-3 | P2 | Build a regression set for the review skill from known-bad diffs, such as an open security group, a removed `moved` block, a plan that replaces `aws_ebs_volume.db_data`, and a wildcard OIDC subject, plus an attempted protected-path write or credential read through an alternate tool that AI-2 must block. Require it to keep passing, and rerun it when the model, prompt, or skill changes. | The skills have no recorded evaluation. |
| AI-4 | P2 | Test prompt-injection handling: seed instructions into a Terraform comment, plan output, and a cloud-init log, and confirm that the review treats them as data and reports them. | Untested. |
| AI-5 | P3 | Record provenance in a pull request template: the agent and model, the reviewed commit range, the checks run, and the human reviewer. | No pull request template. |
| AI-6 | P3 | Give each agent task a budget of rounds, time, tool calls, and cost. Stop on repeated denied or failed actions, and send unresolved disagreement to a human instead of more agent rounds. | Both skills stop once material objections are resolved or stated as blockers; neither sets a budget. |

## Requires an application change

`app/` is frozen for the challenge, so these items wait until after it.

| ID | Priority | Improvement | Current state |
| --- | --- | --- | --- |
| APP-1 | P1 | In-app accounts and CSRF protection, if edge authentication under SEC-1 does not meet the access decision. | No authentication or CSRF token on the form ([index.php](../app/index.php)). |
| APP-2 | P2 | TLS from PHP to MariaDB, with a server certificate on the database and verification in the client. | Unencrypted MySQL protocol ([db.php](../app/db.php)). |
| APP-3 | P3 | Split liveness from readiness so the ASG can use ELB health without replacing the whole fleet during a database outage. | The ASG uses EC2 health by design because `/health.php` includes the database ([app.tf](../app.tf), [health.php](../app/health.php)). |
| APP-4 | P3 | Read/write splitting, needed before read replicas (ARCH-3) help. | Every query goes to one host from `config.ini` ([db.php](../app/db.php)). |

## Scaling plan

The app tier runs 2 to 4 `t3.micro` instances behind the internal ALB and scales
on 50% average CPU. The load test showed the group scaling out and new servers
serving traffic. It did not establish a supported concurrent-user count
([architecture](architecture.md#current-limitations)). Known constraints from the
configuration ([app.tf](../app.tf), [db.tf](../db.tf)):

- New servers install packages before passing health checks; the health check
  grace period is 300 seconds and the scaling warmup is 120 seconds.
- Instance refresh keeps 50% healthy, so at minimum size one server carries the
  load during a refresh; targets drain for 30 seconds on deregistration.
- `t3` launches in unlimited mode by default, so sustained load above baseline
  bills surplus credits instead of throttling.
- Every app server shares one Nginx server, one MariaDB server, and one 10 GiB gp3
  data volume, so their connections, CPU, and I/O cap the tier.

Stages:

1. **Measure.** In the IAC-1 staging environment, run a parameterized load profile
   (request rate, read/write mix, ramp, duration) up to failure. Agree thresholds
   for p95 latency, error rate, and cost per hour first. Record the highest
   sustained request rate per app server within them and the first resource to
   saturate. The later stages depend on this result.
2. **Scale the app tier efficiently.** IAC-3 shortens launch time. Add a warm pool
   if scale-out still trails traffic ramps. Switch to `ALBRequestCountPerTarget` if
   request rate leads CPU, set `app_max_size` from measurements, and move to a
   non-burstable family if surplus credit charges appear. Trigger: p95 latency,
   error rate, or credit charges breaching thresholds at peak.
3. **Watch the shared tiers.** Track Nginx CPU and connections, and database CPU,
   connections, I/O, and query latency. When one of them saturates first, or
   availability misses the OBS-4 SLO, the next step is ARCH-1 or ARCH-2.

## Beyond the target architecture

Each change replaces a component the [README](../README.md) requires.

| ID | Change | Replaces | Trigger |
| --- | --- | --- | --- |
| ARCH-1 | A public ALB across two AZs, in front of an Nginx Auto Scaling group or instead of Nginx, optionally behind CloudFront. AWS WAF attaches to an ALB or CloudFront distribution, not to an EC2 instance. | The single Nginx server with an Elastic IP | The web server limits availability or throughput, or the service needs a WAF |
| ARCH-2 | A MariaDB replica in a second AZ with a tested promotion runbook, or RDS for MariaDB Multi-AZ, which also takes over backups, patching, and failover. | The single EC2 MariaDB server | REL-1 and REL-2 cannot meet the agreed RPO and RTO, or database operations cost too much time |
| ARCH-3 | Read replicas or a cache in front of the database, after APP-4. | Single-server reads | Database reads saturate first in stage 1 or 3 |
| ARCH-4 | Systems Manager Session Manager for IAM-authorized, logged sessions with no inbound SSH or key pairs. Verify the agent on the 26.04 AMI. | The bastion and SSH key pair | Audit requirements for administrative access |
| ARCH-5 | Containers on ECS with Fargate for the app tier. | The EC2 Auto Scaling group | Release frequency makes AMI builds and instance refreshes the bottleneck |
| ARCH-6 | A pilot-light copy in a second region with cross-region backup copies. | Single-region deployment | The business must survive a region outage |

## Exit criteria

A priority is complete only when every item at that priority is verified or has a
recorded decision, with an owner, to defer it and accept the risk. Lower-priority
prerequisites move up with the item that needs them; for example, REL-2 pulls
IAC-1 into P1. The checks below are representative evidence, not the whole list.

P1 checks:

- The public URL serves only HTTPS, with HTTP redirected, and the SEC-1 access
  decision is recorded and enforced.
- An apply can run only a saved plan identified by commit SHA and digest, and no
  plan or drift run uses the apply role.
- Test calls show that a runtime role's effective permissions outside its
  boundary are denied, and that the deploy role cannot remove or change the
  boundary or the tags its conditions rely on.
- Pushes to `main` require a reviewed pull request with passing checks (CD-3).
- The running AMI is within the agreed patch cadence (SEC-5).
- A production destroy plan fails on the data volume (REL-3).
- A restore from a scheduled backup into a non-production environment matched the
  recorded row hashes within the agreed RPO and RTO.
- A test alarm reached its destination, and logs from a terminated app server are
  readable in CloudWatch Logs.
- Audit, flow log, and GuardDuty findings each have a named owner.
- Agent sessions run with no deploy credentials.

P2 checks:

- CI fails a pull request on lint, policy, or shellcheck findings, and every
  action is pinned to a SHA.
- SSM resolves to endpoint private addresses, and app/DB roles can retrieve the
  required parameter without NAT access, without printing its value. Endpoint
  policy tests reject unrelated parameter reads.
- After package dependencies are removed, the database security group has no
  internet egress rule, and a fresh boot still succeeds.
- A password rotation completed with no instance replacement and no failed health
  checks.
- A staging account runs restore drills and load tests apart from production.
- The review regression set passes and includes the AI-4 injection cases.

P3 items start from stage 1 measurements, not from a date.

## Dependencies

- SEC-8's SSM endpoint can precede IAC-3; removing package internet access waits
  for IAC-3 or a controlled package source. IAC-3 also precedes scaling stage 2.
- SEC-8 covers Parameter Store. SEC-9/ARCH-4 additionally need `ssmmessages`
  connectivity for Run Command/Session Manager; review agent, logging, and other
  feature dependencies before claiming those workflows work without NAT.
- SSM agent registration and managed-instance permissions come before SEC-9 and
  ARCH-4.
- IAC-1 comes before REL-2, stage 1, and the module boundaries in IAC-5.
- REL-1 comes before REL-2.
- CD-1 and CD-2 change the pipeline and bootstrap together with any OIDC trust
  change; SEC-3 lands with or after CD-2.
- SEC-2 comes before the `X-Forwarded-Proto` part of SEC-11.
- APP-4 comes before ARCH-3; ARCH-1 comes before AWS WAF.
- AI-3 comes before AI-4 becomes a standing regression check.

## References

- [AWS Systems Manager interface VPC endpoints (PrivateLink)](https://docs.aws.amazon.com/systems-manager/latest/userguide/setup-create-vpc.html)

- [Terraform module guidance](https://developer.hashicorp.com/terraform/language/modules/develop)
  and [S3 backend locking](https://developer.hashicorp.com/terraform/language/backend/s3)
- [AWS Well-Architected: back up data (REL09)](https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/back-up-data.html)
- [Service Authorization Reference for EC2](https://docs.aws.amazon.com/service-authorization/latest/reference/list_ec2.html)
- [ACM exportable public certificates](https://docs.aws.amazon.com/acm/latest/userguide/acm-exportable-certificates.html)
  and [AWS WAF protected resources](https://docs.aws.amazon.com/waf/latest/developerguide/waf-chapter.html)
- [Burstable instances in unlimited mode](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-performance-instances-unlimited-mode.html)
- [GitHub deployments and environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments)
  and [GitHub plans](https://docs.github.com/en/get-started/learning-about-github/githubs-plans)
- [Building effective agents](https://www.anthropic.com/research/building-effective-agents)
  and [Demystifying evals for AI agents](https://www.anthropic.com/research/demystifying-evals-for-ai-agents)
