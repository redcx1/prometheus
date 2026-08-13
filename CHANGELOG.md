# Changelog

All notable changes to this role will be documented here.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Versioning: [Semantic Versioning](https://semver.org/).

## [Unreleased]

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
