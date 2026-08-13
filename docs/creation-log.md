# Prometheus Role — ANVIL Demo: AI-Assisted Role Creation

> This document captures the end-to-end creation of the `prometheus` product role
> using Claude Code (Sonnet 4.6) inside the ANVIL platform. It is intended as a
> demonstration of the AI-assisted Ansible development workflow — from design to
> passing tests — in a single session.

---

## Session overview

| Item | Detail |
|---|---|
| Date | 2026-08-13 |
| Platform | ANVIL — Ansible-Native Verified Infrastructure Lab |
| AI assistant | Claude Code (Sonnet 4.6) |
| Skill invoked | `/new-role` → `.claude/skills/new-role/` |
| Agents used | `role-scaffolder`, `test-runner` (×3), `researcher` |
| Total wall time | ~3 hours (design → Tier-2 green, Tier-3 substrate wired) |
| Outcome | Tier-2 molecule PASS (all 8 phases); register `prometheus-tier2-001` |

---

## Phase 0 — Classify and design (~30 min)

**Prompt:** *"can you create a role for prometheus as an additional monitoring solution, use the monitoring orchestrator to be sure that it can integrate"* → *"wait one second, can i get you to go into plan mode and set this up properly"*

The assistant entered plan mode and ran the role-definition doctrine:

- **Kind**: product role (Prometheus is a concrete monitoring product)
- **Family**: `monitoring_stack` (existing dispatcher)
- **Shared interface**: `action`, `prometheus_*` — no rename
- **Variants**: `prometheus_role: server | node_exporter` — one role, two deploy modes

Two design decisions required genuine judgment — the assistant surfaced them as explicit choices:

| Question | Options | Decision |
|---|---|---|
| Alertmanager placement | Separate role vs. co-installed on server | **Co-installed, toggled by `prometheus_alertmanager_enabled`** |
| `monitor` action design | Native prometheus only vs. blackbox + alerting rules | **Blackbox exporter (http/tcp/ping) + alerting rules (systemd/process)** |

Key design decisions locked in:
- Binary install from GitHub releases (no RHSM/package repo — CI works without subscription)
- `prometheus_execute: false` dry-run gate (platform standard)
- Dict-map dispatcher pattern (`_prometheus_action_map` in defaults — avoids BUG-084)
- `include_role` in `monitoring_stack` (first use there — deliberate anti-sprawl)

---

## Phase 1 — Repository (~10 min)

GitHub push of the ANVIL orchestration repo requested mid-session. Constraint surfaced: SSH binary absent inside the Claude Code container — push must come from the host terminal. Script written: `bin/create-github-prometheus-repo.sh`.

GitLab repo (`ansible-role-prometheus` in `cx-ansible-galaxy/roles`) noted as a manual creation step — tooling never creates repos as a side effect.

---

## Phase 2 — Scaffold (~45 min)

**Skill**: `/new-role` → **Agent**: `role-scaffolder`

The scaffolder executed the 14-step checklist from `docs/scaffolding-templates.md` inside the Execution Environment and iterated lint + molecule until clean.

**Files created (36 total):**

```
roles/prometheus/
├── defaults/main.yml          action map, all tunables, monitoring_spec, firewall
├── meta/argument_specs.yml    typed interface — 6 actions, prometheus_role, booleans
├── meta/main.yml              acme namespace, EL9 platform, Galaxy tags
├── tasks/
│   ├── main.yml               single dict-map dispatch (grafana pattern)
│   ├── install.yml            fans out to install_server / install_node_exporter
│   ├── install_server.yml     user/group/dirs, binary download, systemd units
│   ├── install_node_exporter.yml
│   ├── configure_server.yml   renders prometheus.yml.j2 + alertmanager.yml.j2
│   ├── service.yml            shared started/stopped/restarted
│   └── monitor.yml            monitoring_spec → blackbox targets + alerting rules
├── handlers/main.yml
├── templates/                 7 Jinja2 templates
├── molecule/default/          Tier-2 scenario (UBI9 ubi-init, 2 platforms)
├── REQUIREMENTS.yml           PROMETHEUS-FR-001 through 005
├── README.md                  Red Hat certified-content standard
└── docs/prometheus.md + firewall.md
```

**Bug found during scaffold — BUG-021:**
Galaxy tag `node_exporter` was rejected by `ansible-lint --profile production` (`meta-no-tags` rule — underscores not allowed in Galaxy tag names). Fixed inline: `node_exporter` → `nodeexporter`. Logged in BUGFIXES.md with sweep scope for all role repos.

---

## Phase 3 — monitoring_stack wiring (~40 min)

Six files updated in the `monitoring_stack` orchestrator:

| File | Change |
|---|---|
| `defaults/main.yml` | `mon_apply_prometheus_server: false`, `mon_apply_node_exporter: false`, tunables |
| `tasks/baseline.yml` | Conditional includes for prometheus_server.yml and node_exporter.yml |
| `tasks/prometheus_server.yml` _(new)_ | 3× `include_role: prometheus` (install/configure/started) |
| `tasks/node_exporter.yml` _(new)_ | 2× `include_role: prometheus` (install/started) |
| `meta/argument_specs.yml` | Added `prometheus_server`, `node_exporter` to `mon_action` choices |
| `handlers/main.yml` | Prometheus + node_exporter restart handlers |

`requirements.yml` updated. Inventory `group_vars/all.yml` bare-file doctrine violation fixed (migrated to folder structure).

---

## Tier-2 molecule testing — three runs, four bugs (~60 min total)

**Agent**: `test-runner` (launched three times)

All bugs were **test-harness issues** — role source was correct throughout.

### Run 1 (~38 min) — FAIL

| Bug | Location | Root cause |
|---|---|---|
| BUG-019 | `molecule/default/molecule.yml` | `ansible_host: localhost` in provisioner `host_vars` told the Docker connection plugin to exec into a container named "localhost" — doesn't exist; all tasks UNREACHABLE (rc=4) |
| BUG-020 | `molecule/default/verify.yml` | URI checks targeted `localhost:9090/9093/9100` — unreachable from EE's own network namespace; published ports are on the host network |

**Fixes**: removed `ansible_host` from molecule.yml; changed URI targets to `host.containers.internal`.

### Run 2 (~6 min) — FAIL

| Bug | Location | Root cause |
|---|---|---|
| BUG-022 | `molecule/default/molecule.yml` | `become: true` calls `sudo` unconditionally even when already root. `sudo` absent from `ubi9/ubi-init` → rc=127, reported as module deserialization failure |

**Fix**: added `ansible_become: false` to both platform entries in provisioner `host_vars`. Correctly composes with BUG-019 fix — only `ansible_become` set, not `ansible_host`.

### Run 3 (~15 min) — PASS ✓

| Phase | Result |
|---|---|
| dependency | WARNING (no requirements.yml — expected) |
| destroy (pre) | PASS |
| syntax | PASS |
| create | PASS — both ubi-init containers up |
| converge 1st | PASS — prometheus-server ok=33 changed=19 / node ok=15 changed=5 |
| converge 2nd (idempotence) | PASS — **changed=0** on both hosts |
| verify | PASS — localhost ok=9 changed=0 failed=0 |
| destroy (final) | PASS — containers confirmed removed |

**Verify assertions:**
- `http://host.containers.internal:9090/-/healthy` → HTTP 200
- `http://host.containers.internal:9093/-/healthy` → HTTP 200
- `http://host.containers.internal:9100/metrics` → HTTP 200
- `/etc/prometheus/prometheus.yml` slurp + assert on `global:` block → passed

**Register entry**: `prometheus-tier2-001` logged in `roles/cmdb/vars/platform_tests.yml`.

---

## Phase 4 — Tier-3 substrate (~30 min)

UBI9 + SSH containers built and wired into the orchestration repo:

| File | Purpose |
|---|---|
| `files/podman/prometheus/Containerfile` | UBI9 base + openssh-server + python3 + tar/curl |
| `files/podman/prometheus/entrypoint.sh` | SSH key injection + sshd foreground |
| `files/podman/prometheus_node/Containerfile` | Same for node_exporter container |
| `files/podman/prometheus_node/entrypoint.sh` | Same pattern |

Orchestration repo wiring:
- `tests/pods/prometheus.yml` — SSH :2205, Prometheus :9090, Alertmanager :9093
- `tests/pods/prometheus_node.yml` — SSH :2206, node_exporter :9100
- `inventories/test/hosts.yml` — `prometheus_hosts` + `prometheus_node_hosts` groups
- `playbooks/ci/testenv/start.yml` + `stop.yml` — prometheus containers wired
- `playbooks/ci/verify/prometheus.yml` — Tier-3 verify playbook

---

## Key design decisions

| Decision | Rationale |
|---|---|
| Binary install from GitHub releases | No RHSM/package repo dependency — CI pulls without subscription |
| Alertmanager co-installed on server | Simplifies topology; inventory toggles it off for environments that separate it |
| `monitor` action: blackbox + alerting rules | Engine-neutral `monitoring_spec` contract; mirrors nagios `monitor` action design |
| Dict-map dispatcher (grafana pattern) | Avoids BUG-084 (bare-string `include_tasks` misparses Jinja operators) |
| `include_role` in monitoring_stack | Anti-sprawl: new engines delegate to their standalone role rather than inlining tasks |
| UBI9 substrate | Standard ANVIL base; prometheus has no distro-specific packaging requirement |

---

## Agents and skills used

| Agent / Skill | Location | Used for |
|---|---|---|
| `/new-role` skill | `.claude/skills/new-role/` | Phased workflow — classification, design breakpoints, scaffold delegation |
| `role-scaffolder` agent | `.claude/agents/role-scaffolder.md` | Built all 36 role files, iterated lint inside EE |
| `test-runner` agent (×3) | `.claude/agents/test-runner.md` | Lint + molecule in EE; diagnosed 4 bugs across 3 runs |

---

## Bugs logged this session

| Bug | Class | Description |
|---|---|---|
| BUG-021 | Lint | Galaxy tag underscore (`node_exporter`) — renamed to `nodeexporter` |
| BUG-019 | Molecule harness | `ansible_host: localhost` broke Docker connection plugin → UNREACHABLE |
| BUG-020 | Molecule harness | `localhost` URI targets unreachable from EE network namespace |
| BUG-022 | Molecule harness | `sudo` absent from ubi-init; `become: true` on already-root container fails |

All four are in `BUGFIXES.md` in the orchestration repo with full root causes and search scope.

---

## Pending at session close

- [ ] Pin UBI9 image digests in `files/podman/*/Containerfile` (requires `podman pull` on host)
- [ ] Create `ansible-role-prometheus` on GitLab (`cx-ansible-galaxy/roles` — private, empty)
- [ ] Create `redcx1/prometheus` on GitHub — run `bin/create-github-prometheus-repo.sh` from host
- [ ] Push from host terminal once repos exist
- [ ] Tag `v0.1.0`
- [ ] CMDB registration
- [ ] Tier-3 functional run (`playbooks/ci/testenv/start.yml` → `verify/prometheus.yml` → `stop.yml`)
