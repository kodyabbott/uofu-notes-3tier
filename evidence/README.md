# Evidence

Screenshots and execution records for the challenge, including the Part 3
demonstrations and Part 5 cleanup. Screenshots are from the AWS console
(us-east-1) and the application. The application shows UTC. Console frames show whichever
zone the console labels in that frame: the CloudWatch alarm frames are in UTC,
the Auto Scaling activity and CloudTrail frames are in Mountain time (UTC minus
6). The procedures behind each demonstration are in
[docs/operations.md](../docs/operations.md).

## Application and serving instance

The home page prints the app instance that served the request. Any of the
`*-notes-*` files below shows it; `load-test-08` and `load-test-09` show the two
instances the autoscaler added.

## Load test and scale-out (2026-10-20, 02:15 to 02:35 UTC)

`loadtest/run.sh` ran with 8 workers against `/load.php?ms=500` through the web
server, as a 900 second run with an overlapping 720 second run started once the
group had scaled, to keep the alarm active while screenshots were taken. Average
CPU rose to about 75%, the target tracking alarm fired at 02:20:23 UTC, the group
launched two instances at 02:20:32 UTC, and both were healthy in the target group
by 02:22:25 UTC, within about two minutes of launch.

| File | Shows |
| --- | --- |
| `load-test-01-cloudwatch-alarm-high-in-alarm.png` | `TargetTracking-notes-app-AlarmHigh` in ALARM, threshold 50, 3 of 3 datapoints (graph in UTC) |
| `load-test-02-cloudwatch-alarms-list.png` | Both target tracking alarms; AlarmHigh last changed 02:20:23 UTC |
| `load-test-03-asg-activity-history-2-to-4.png` | Activity history: alarm triggered the policy, desired capacity 2 to 4, two launches at 8:20:32 PM Mountain |
| `load-test-04-asg-instances-4-healthy.png` | Auto Scaling group with 4 InService, healthy, across two AZs |
| `load-test-05-target-group-4-healthy.png` | Target group with all four targets healthy, including the two new ones |
| `load-test-06-alb-resource-map-4-targets.png` | Load balancer resource map, 4 of 4 targets healthy |
| `load-test-07-alb-monitoring-healthy-hosts-2-to-4.png` | ALB metrics: healthy hosts stepping from 2 to 4, request spike |
| `load-test-08-app-served-by-new-i-0f5c1ab0a7997b569.png` | Page served by a new instance |
| `load-test-09-app-served-by-new-i-094d53070393f96b7.png` | Page served by the other new instance |
| `load-test-10-app-served-by-original-i-0395d21777bf58961.png` | Page served by an original instance |
| `load-test-11-app-served-by-original-i-05843a631c2d5a472.png` | Page served by the other original instance |
| `load-test-12-ec2-instances-public-ip-only-web-bastion.png` | All instances; only the web server and bastion have public addresses |

## Database replacement (2026-10-20, 18:35 to 18:41 UTC)

The database server `i-083f73a1d78e1d581` was stopped cleanly, its data volume
`vol-057d7e692484adf0c` was snapshotted, and a plan saved with
`terraform plan -replace=aws_instance.db -out=...` was reviewed and then applied.
That destroyed the server and created `i-092fbd57b6fab158c` at the same private
IP with the same volume attached. No data was imported after the replacement;
the rows came back from the retained volume. CloudTrail establishes the instance
and disk lifecycle; the row contents were verified by comparing per-row hashes
captured before and after.

An earlier replacement that day failed its persistence check: the inherited
runbook's `/var/lib/mysql` path is not where the Ubuntu 26.04 MariaDB package
keeps its data, so the volume was mounted at the wrong place and one automated
test note was lost with the old root disk. The bootstrap was corrected to use
`/var/lib/mariadb` and to refuse to serve the application unless MariaDB's real
data directory is on the volume. The two user notes written before that fix were
carried onto the corrected volume by a table dump. `db-replace-01` and `02`
show those two notes as they were at 18:13 UTC, before the fix; the console frames
and the "after" frames are from the replacement run after the fix. The marker
note written at 18:34 UTC, between the carry-over and the final replacement, has
no "before" screenshot of its own; it appears in the "after" frames.

| File | Shows |
| --- | --- |
| `db-replace-01-notes-before-served-by-i-0f5c1ab0a7997b569.png` | The two user notes at 18:13 UTC, before the fix rollout and the replacement |
| `db-replace-02-notes-before-served-by-i-05843a631c2d5a472.png` | Same two notes from the other app instance |
| `db-replace-03-cloudtrail-old-db-i-083f73a1d78e1d581-stopped-detached-terminated.png` | CloudTrail: old DB launched 12:31, volume attached, StopInstances 12:35 and 12:36, DetachVolume 12:37:01, TerminateInstances 12:37:12 (Mountain) |
| `db-replace-04-cloudtrail-new-db-i-092fbd57b6fab158c-launched-same-volume-attached.png` | CloudTrail: new DB RunInstances 12:37:23, AttachVolume of `vol-057d7e692484adf0c` 12:37:47 (Mountain) |
| `db-replace-05-volume-vol-057d7e692484adf0c-attached-to-new-db.png` | Volume created Oct 19 18:33 Mountain, encrypted, attached to `i-092fbd57b6fab158c` on `/dev/sdf` |
| `db-replace-06-ec2-notes-db-single-running-instance.png` | One running `notes-db` instance, `i-092fbd57b6fab158c`, no public IP |
| `db-replace-07-notes-after-served-by-i-05843a631c2d5a472.png` | All four notes after the replacement: the two originals, a marker written at 18:34 UTC before the swap and one written at 18:39 UTC after it |
| `db-replace-08-notes-after-served-by-i-0f5c1ab0a7997b569.png` | Same four notes from the other app instance |

## SSH through the bastion (2026-10-20, 22:27 UTC)

From the workstation, with the challenge key loaded in the SSH agent: the
bastion directly, then the database server and both app servers through the
bastion with `ssh -J`. The app and database servers have no public addresses
and accept SSH only from the bastion's security group.

| File | Shows |
| --- | --- |
| `ssh-01-bastion-then-db-and-both-app-servers.png` | Bastion `ip-10-0-0-187`; database `ip-10-0-20-10` with `/var/lib/mariadb` on `/dev/nvme1n1` and MariaDB active; app servers `ip-10-0-10-141` and `ip-10-0-11-195` with Apache active and `/health.php` returning ok |
| `ssh-01-bastion-then-db-and-both-app-servers.txt` | The same session as text |

## Destroy, redeploy, and final cleanup (October 20, 2026)

The application stack was destroyed, rebuilt from the same revision, smoke-tested,
and destroyed again from 18:42 to 19:13 Mountain time (October 21, 00:42 to
01:13 UTC). All three operations ran through GitHub Actions at commit
`fbc09deb96032048dc728f6aa9706fcd87ab0ef1`.

| Step | GitHub Actions run | Result |
| --- | --- | --- |
| First destroy | [39522931042](https://github.com/kodyabbott/uofu-notes-3tier/actions/runs/39522931042) | Success; 62 resources destroyed |
| Fresh deployment | [39523680053](https://github.com/kodyabbott/uofu-notes-3tier/actions/runs/39523680053) | Success; 62 resources created |
| Final destroy | [39525636687](https://github.com/kodyabbott/uofu-notes-3tier/actions/runs/39525636687) | Success; 62 resources destroyed |

The rebuilt application started with an empty notes table, without an import of
old notes or manual application repairs. The screenshots below show the empty
page through both app servers, followed by Kody's `testing 1` note. That note was
written through `i-010ad9afeb4bf9838` and read through both app servers.

A subsequent live smoke test passed 20 consecutive health checks and used five
labeled notes to verify writes through both app servers. Both servers also served
pages containing all six notes, including `testing 1`; both load balancer targets
were healthy. Codex and Claude independently checked the results. The screenshots
below precede those five automated writes.

| File | Shows |
| --- | --- |
| [redeploy-01-ec2-new-running-and-old-terminated.png](redeploy-01-ec2-new-running-and-old-terminated.png) | Five new instances running and five previous instances terminated; several new status checks are still initializing |
| [redeploy-02-github-actions-apply-success.png](redeploy-02-github-actions-apply-success.png) | Successful fresh deployment at `fbc09de`; the summary shows a plan for 62 creates |
| [redeploy-03-empty-notes-served-by-i-0548fdcf933923818.png](redeploy-03-empty-notes-served-by-i-0548fdcf933923818.png) | Empty notes page served by the app instance in us-east-1b |
| [redeploy-04-empty-notes-served-by-i-010ad9afeb4bf9838.png](redeploy-04-empty-notes-served-by-i-010ad9afeb4bf9838.png) | Empty notes page served by the app instance in us-east-1a |
| [redeploy-05-note-served-by-writer-i-010ad9afeb4bf9838.png](redeploy-05-note-served-by-writer-i-010ad9afeb4bf9838.png) | `testing 1` read through the same instance that wrote it |
| [redeploy-06-note-served-by-other-app-i-0548fdcf933923818.png](redeploy-06-note-served-by-other-app-i-0548fdcf933923818.png) | The same note read through the other app instance |

Before the first destroy, the database was backed up as a private AMI covering
its root and data volumes, with a separate snapshot of each volume as well.
Those four completed snapshots and three historical snapshots were initially retained;
Kody subsequently removed the snapshots on October 20, as recorded below.
The original four notes were also saved in a private SQL dump; a restore into an
isolated scratch schema matched the original schema, count, and ordered row
hashes. Before the final destroy, Nginx was stopped and all six notes from the
rebuilt application were exported to a separate private SQL dump, with count and
hash checks. The six-note dump has not had a restore rehearsal; AMI boot recovery
has not been rehearsed either.

After the final destroy, the root Terraform state contained no managed resources,
and all 21 cleanup checks passed. Codex and Claude independently verified that
the application instances, volumes, networking, load balancer, scaling resources,
SSM parameter, and runtime IAM resources were gone. The recovery AMI, seven
snapshots, and seven separate bootstrap resources remained intentionally retained;
unrelated account resources were left intact. This describes the inventory at the
time of those checks. Kody subsequently confirmed removing the snapshots on
October 20. The EC2 dashboard captured at 21:13 Mountain time shows zero snapshots
and zero instances, Auto Scaling groups, load balancers, Elastic IPs, and volumes
in us-east-1. The dashboard does not establish the later status of the recovery
AMI or the separately managed bootstrap resources. Private SQL dumps and raw
operational records are outside this repository.

| Final cleanup screenshot | Shows |
| --- | --- |
| [destroy-01-github-actions-success.png](destroy-01-github-actions-success.png) | Successful final-destroy workflow and destroy job for run 39525636687. The displayed summary is the plan for 62 deletions; the completed apply log confirms 62 resources destroyed. |
| [destroy-02-ec2-dashboard-after-cleanup.png](destroy-02-ec2-dashboard-after-cleanup.png) | EC2 dashboard in us-east-1 after cleanup, with zero instances, Auto Scaling groups, load balancers, Elastic IPs, volumes, and snapshots. |

## AI-assisted development sessions

[Edited Codex and Claude transcripts](sessions/index.html) record the technical
prompts, agent coordination, tool calls, tests, failures, and corrections through
October 20, 2026, 22:40 UTC. Download or clone the repository and open
`evidence/sessions/index.html` in a browser to read the HTML pages.

feedback, interview logistics, unrelated discussion, private context, browser
and authentication interactions, images, internal model reasoning, and sensitive
identifiers are omitted or redacted. UTC timestamps, source-line
references, and snapshot hashes explain the scope. The original logs remain
private and are not included in Git. This archive is separate from `NOTES.md`.

## Cleanup evidence captured

The final-destroy workflow screenshot and post-cleanup EC2 dashboard screenshot
are included above, alongside the destroy/redeploy run links and execution record.
