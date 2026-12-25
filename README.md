# Securing Kubernetes Workloads with Kyverno

Policy-as-Code for a Kubernetes cluster that runs the vProfile application.
[Kyverno](https://kyverno.io) checks every workload before it enters the cluster,
adds secure defaults, and prepares every new namespace. Policy Reporter shows the
results, exposes them to Prometheus and sends violations to Slack.

```
 pull request ──> GitHub Actions: validate-policies.sh ──> main ──> 06-apply-policies.sh
                                                                          │
 kubectl apply ──> API server ──> Kyverno (3 replicas) <──────────────────┘
                                   1. mutate    add secure defaults
                                   2. validate  reject what breaks a rule
                                   3. generate  baseline for new namespaces
                                        │
                                  policy reports ──> Policy Reporter ──> dashboard
                                                          ├──> Prometheus
                                                          └──> Slack (high severity)
```

## Policies

| Policy | Type | What it does |
|---|---|---|
| `disallow-privileged` | validate | No privileged containers, no privilege escalation |
| `require-run-as-non-root` | validate | `runAsNonRoot: true`, never user ID 0 |
| `require-resources` | validate | CPU and memory requests and limits in every container |
| `restrict-images` | validate | Trusted registries only, no `latest` tag |
| `disallow-host-access` | validate | No hostNetwork, hostPID, hostIPC or hostPath |
| `add-secure-defaults` | mutate | Adds a missing security context and missing resources |
| `add-standard-labels` | mutate | Adds `team` and `environment` |
| `generate-default-deny` | generate | NetworkPolicy that blocks all traffic |
| `generate-namespace-limits` | generate | ResourceQuota and LimitRange |
| `clone-pull-secret` | generate | Copies the image pull Secret and keeps the copies in sync |

`kube-system` and `kyverno` are excluded from every policy.

## Folders

| Path | Content |
|---|---|
| `policies/` | The policies and the approved exceptions |
| `environments/audit`, `environments/enforce` | The same policies in the two modes |
| `tests/` | Kyverno CLI tests, compliant and non-compliant manifests |
| `validate-policies.sh` | Runs all tests, locally and in GitHub Actions |
| `application/` | vProfile: Tomcat, MariaDB, Memcached, RabbitMQ |
| `observability/` | Prometheus and node-exporter |
| `demo/` | An insecure old application, before and after the fix |
| `helm/` | Values for Kyverno and Policy Reporter |
| `scripts/` | The steps below |

## Run it

Needs Ubuntu with Docker, Minikube and kubectl, 4 CPUs and 6 GB of memory. Stop
other Minikube clusters first (`minikube stop -p <name>`).

```bash
bash scripts/01-install-tools.sh        # Helm and the Kyverno CLI
bash scripts/02-create-cluster.sh       # Minikube profile "kyverno" with Calico
bash scripts/03-install-kyverno.sh      # 3 admission controller replicas
bash scripts/04-build-image.sh          # Tomcat image, loaded into the cluster
bash scripts/05-deploy-workloads.sh     # application, monitoring, insecure demo

bash scripts/06-apply-policies.sh audit # report only, nothing is blocked
bash scripts/07-install-policy-reporter.sh
bash scripts/set-slack-webhook.sh       # asks for the webhook, typed hidden
bash scripts/reports.sh failures        # what would be blocked

bash scripts/remediate-legacy.sh        # fix the insecure application
bash scripts/06-apply-policies.sh enforce
bash scripts/acceptance-test.sh         # checks the acceptance criteria
bash scripts/test-alert.sh              # one blocked Pod, one Slack alert
bash scripts/open-dashboards.sh         # Policy Reporter, Prometheus, vProfile
```

`bash scripts/cleanup.sh` deletes the cluster.

## From Audit to Enforce

1. The workloads run before any policy exists.
2. All validate rules start with `failureAction: Audit`. Background scanning also
   checks the workloads that were already running. `demo/legacy-app.yaml` fails
   five rules.
3. `demo/legacy-app-fixed.yaml` corrects them. `node-exporter` really needs the
   node, so it gets a `PolicyException` for that one DaemonSet and those two
   rules. The policy itself stays strict. Exceptions work only in the
   `platform-config` namespace, so an application team cannot exempt itself.
4. `06-apply-policies.sh enforce` refuses to continue while a violation is open.

## Changing a policy

Git is the source of truth. `06-apply-policies.sh` applies only a clean copy of
`origin/main`.

1. Create a branch, change the policy and its test, run `bash validate-policies.sh`.
2. Open a pull request. GitHub Actions runs the same script.
3. Review and merge, then `git switch main && git pull` and apply.

To enforce this, protect `main` in GitHub (Settings > Rules > Rulesets): require a
pull request and the status check `validate-policies`.

## Design decisions

**Rejected or completed?** The project asks for two things about a Pod without
resource limits: reject it in `vprofileapp`, and complete it with defaults. Both
are true here. Namespaces get defaults by default. A namespace with the label
`policy.vprofile.io/resource-defaults: disabled`, such as `vprofileapp`, is strict
and rejects the Pod, because production teams should size their own workloads.

**Insecure values are never corrected silently.** The mutation only fills in what
is missing. `privileged: true` or `runAsUser: 0` stays as written and is rejected
with a message.

**Versions.** Kyverno is pinned to 1.19.2 (chart 3.9.2). From 1.20 on Kyverno no
longer runs `ClusterPolicy`; the replacement is `ValidatingPolicy`,
`MutatingPolicy` and `GeneratingPolicy`. Move the policies before upgrading.

**Blocked requests** never become resources, so they have no report of their own.
The Kyverno plugin of Policy Reporter turns their events into reports with the
source `Kyverno Event`. That brings them to the dashboard and to Slack.

**Severity filter.** Slack receives `high` and `critical` only. `require-resources`
is `medium` and stays on the dashboard.

## Metrics

Prometheus reads Policy Reporter, Kyverno and node-exporter. Useful queries:

- `compliance:pass_ratio`: share of results that pass, over time
- `compliance:policy_failures:count`: open violations per namespace and policy
- `compliance:blocked_requests:count`: requests that Kyverno blocked

## Limits of this lab

- One Minikube node: the three Kyverno replicas survive a crashed Pod, not a lost node.
- The registry credentials are placeholders, because all images are public.
- Prometheus keeps its history only as long as its Pod lives.

## Results

Run on Minikube on an Ubuntu VM. All acceptance criteria passed.

- [Kyverno Pods running](docs/screenshots/01-kyverno-pods.png)
- [Policy tests: 48 passed, 0 failed](docs/screenshots/02-cli-tests.png)
- [Violations found in Audit mode](docs/screenshots/03-audit-failures.png)
- [All rules in Enforce mode](docs/screenshots/04-enforce.png)
- [Acceptance criteria](docs/screenshots/05-acceptance.png)
- [Policy Reporter dashboard](docs/screenshots/06-dashboard.png)
- [Slack alert](docs/screenshots/07-slack.png)
