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
- Tier 2 functional molecule scenario (UBI9, 3x HTTP health assertions)
