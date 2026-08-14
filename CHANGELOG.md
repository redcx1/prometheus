# Changelog

All notable changes to this role will be documented here.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Versioning: [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed
- `_prometheus_action_map` moved from `defaults/main.yml` to `vars/main.yml` (role-internal state must not be inventory-overridable)
- All `linux-amd64` hard-codes in install tasks replaced with `linux-{{ prometheus_arch }}` (multi-arch support: amd64, arm64)
- `prometheus_arch` computed variable added to `defaults/main.yml`
- Alertmanager timing vars (`group_wait`, `group_interval`, `repeat_interval`) promoted to role defaults; templates parameterised
- Prometheus global timing vars (`scrape_interval`, `evaluation_interval`) promoted to role defaults; template parameterised
- Blackbox exporter host/port (`prometheus_blackbox_host`, `prometheus_blackbox_port`) promoted to role defaults; template parameterised
- `node_exporter.service.j2`: `User=nobody` replaced with `User={{ prometheus_node_exporter_user }}`
- `tasks/service.yml`: inline `become: true` on node_exporter task replaced with block-level `become: true` (consistent with server pattern)
- `molecule/default/verify.yml`: debug endpoint messages changed from `localhost` to `host.containers.internal`
- `molecule/default/molecule.yml`: added `DIGEST-PIN-REQUIRED` comment on platform images

### Added
- Checksum verification on all three `get_url` download tasks (Prometheus, Alertmanager, node_exporter) — empty string omits the check, populated value enforces SHA-256
- `monitoring_spec: []` and `monitoring_spec_product: ansible` defaults for standalone-first `action: monitor` invocation
- `molecule/default/verify.yml`: alertmanager.yml slurp + `route:` block assertion
- `argument_specs.yml`: added `prometheus_user`, `prometheus_group`, `prometheus_alertmanager_config_dir`, `prometheus_alertmanager_data_dir`, `prometheus_arch`, all checksum vars, timing vars, blackbox vars, `monitoring_spec`, `monitoring_spec_product`
- `# {{ ansible_managed }}` header to all six Jinja2 templates

### Removed
- Redundant `Reload systemd daemon` tasks from `install_server.yml` and `install_node_exporter.yml` — the `prometheus - reload systemd` handler covers this
- `docs/creation-log.md` — session narrative; not a role artifact (ANVIL convention: docs cover the artifact, not the session)

## [0.1.0] — 2026-08-13

### Added
- Initial scaffold: Prometheus server, Alertmanager (co-installed), node_exporter
- Binary install from GitHub releases — no package repo dependency
- `monitor` action: engine-neutral monitoring_spec → blackbox probe targets + alerting rules
- Dry-run gate (`prometheus_execute: false`)
- EDA webhook integration for Alertmanager
- CIS RHEL 9 v2.0.0 / ISM-1521 firewall hardening baseline
- Tier 2 functional molecule scenario (UBI9, 3× HTTP health assertions) — PASS, register `prometheus-tier2-001`
- Tier 3 substrate: UBI9 SSH containers (`files/podman/prometheus/`, `files/podman/prometheus_node/`)
- `tests/roles/prometheus` symlink for standalone ansible-lint invocations
- wired into `monitoring_stack` orchestrator via `include_role` (anti-sprawl pattern)

### Fixed
- BUG-021: Galaxy tag `node_exporter` rejected by Galaxy (underscores not allowed) — renamed to `nodeexporter`
- BUG-019: `ansible_host: localhost` in molecule provisioner host_vars caused Docker connection plugin to exec into a container named "localhost" → all tasks UNREACHABLE
- BUG-020: URI health checks in verify.yml used `localhost` — unreachable from EE network namespace; changed to `host.containers.internal`
- BUG-022: `become: true` on already-root ubi-init container calls `sudo` (absent) → rc=127; suppressed with `ansible_become: false` in molecule provisioner host_vars
