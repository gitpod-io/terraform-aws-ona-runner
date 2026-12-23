# S3 CA downloads using the environment role

The module can grant the environment VM role read access to a single CA object.
Runtime use is a separate, default-off opt-in requiring a runner release that
supports `CA_BUNDLE_DOWNLOAD_CONFIG`. The pinned release `20261221.1077` predates
this support. Select and verify a compatible release before enabling it.

```hcl
custom_ca_trust_bundle                = "s3://example-ca/roots/bundle.pem"
environment_ca_bundle_s3_object_arn   = "arn:aws:s3:::example-ca/roots/bundle.pem"
environment_ca_bundle_use_instance_role = false
```

First apply the ARN with the switch false, review the plan, and verify effective
`s3:GetObject` access using the actual VM role. Then enable the switch with a
compatible desired image and running runner. The module sends the exact ARN in
the runner task environment as `CA_BUNDLE_DOWNLOAD_CONFIG`; changing the switch
rolls the ECS task. The service
already depends on the environment policy. IAM propagation still needs a check.

For pre-created environment roles, `attach_iam_policies = true` attaches the
module policy. With policy attachment disabled, the customer must grant exact-object
read manually before opt-in. The existing instance profile must contain that role.
The switch is an operator assertion of readiness, not a live permission probe.

The only added action is `s3:GetObject` on that ARN. No listing, writes, bucket-wide
access, new role, or KMS grant is added. Every guest can use the attached VM role;
IMDSv2 is not an authorization boundary. Protect CA writes, including against
customer-added policies and environment-writable log prefixes.

The CA input must be the same canonical S3 URI or object ARN. Percent escapes
(including `a%2Fb.pem`), wildcard characters, URL query/fragment suffixes, braces,
double quotes, backslashes and control characters are rejected in the new mode.
Use a literal key in an ordinary AWS bucket; other partitions/access-point ARNs
are unsupported. Legacy PEM and HTTP(S) behavior is unchanged with the switch off.

Bucket policies, endpoint policies, custom boundaries and SCPs must allow the
object read. Cross-account buckets require an object-specific grant to the VM
role. SSE-KMS requires separately reviewed key-specific decrypt and key policy
permissions; restrict via-S3 and encryption context where applicable. Runner task
CA initialization still requires its existing independent access. S3 must be
reachable before custom trust is installed; do not disable TLS verification.

Recreate affected warm pools after enabling and restart the runner to clear cached
user data. Inspect the active launch template, actual instance versions, and
completed instance refresh. Reconciliation success alone does not prove old
instances were replaced. Validate cold start, prebuild, repeated replenishment
beyond 15 minutes, and denied/missing object startup in an authorized test account.
Local mocked plans and script checks do not replace these live rollout checks.

Before disabling the switch or rolling back to an old runner, delete/disable
impacted S3 warm pools and drain launches: old runners ignore the marker and use
expiring URLs. Keep the read grant while any template or pending boot uses it.
Refresh launch templates before recreating pools. Existing nonempty CA files are
still skipped; rotation/removal in retained VMs is outside this feature.

Activation requires both the desired task image and every running runner task to
be compatible. Inspect the planned/rendered ECS task definition and its pinned
image before enabling; an auto-updated running binary does not establish that the
next task rollout will use a compatible image. Upgrade/replace all old tasks first:
old tasks ignore the marker and continue creating expiring URLs. After activation,
verify the actual running image/version and task definition of every replica,
including `CA_BUNDLE_DOWNLOAD_CONFIG` and `GITPOD_CUSTOM_CA_BUNDLE`. The marker must
contain the approved exact ARN and the source must resolve to that same object.

The task environment is the single activation authority; activation is never
stored in mutable SSM JSON. Old and new SSM writers cannot erase it, and stale
JSON fields cannot activate it. No config-writer quiescence is needed for activation.
Both daemon entry points load source and marker together; the updater preserves
them when replacing images. Changing the switch creates a new task definition;
old tasks retain their previous mode until replaced. Complete the task rollout
before refreshing pools. Disabling the switch rolls tasks with an empty marker
and restores the legacy path, subject to the pool/grant rollback sequence above.

Serialize activation, rollback and key changes with runner image deployments.
The existing updater clones its running task definition, so an image update
concurrent with infrastructure changes can restore the previous task environment.
Pause automatic updates through the existing runner auto-update setting and wait
for in-flight image deployments to finish before changing infrastructure. An
update window alone is insufficient because hotfixes bypass it. Finish the
infrastructure rollout and verify the service's desired task definition and every
running task's source/marker before resuming image updates or refreshing pools.
This is a task-deployment coordination requirement, not SSM-writer quiescence;
general ECS/updater concurrency is outside this CA change.

Changing the single ARN replaces the old grant. Before changing keys, drain old
pools and pending starts, or arrange separately managed overlapping exact-object
grants until all old templates and boots are retired. Preserve required grants
through rollback. Verify actual instance versions and refresh completion.

Download failures and empty results fail closed for transport; this does not
provide end-to-end PEM validation. Existing nonempty files, including restored
snapshot contents, are skipped. This feature does not implement CA rotation.

The restricted-runner module and restricted networking example do not expose a
runner release selector. Activation through these wrappers is unavailable until
their desired default image is verified compatible. The current pinned release
`20261221.1077` predates this feature. Keep the switch off until that requirement
is met; observing an auto-updated task is insufficient.
