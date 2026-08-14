# prometheus

## Description

A **product role** (standalone-first) that automates the full lifecycle of Prometheus
monitoring, Alertmanager, and node_exporter on RHEL 9 and compatible distributions.
All three components are installed from pre-built upstream static Go binaries released
on GitHub — no package repository, no compilation, no subscription required.

The role supports the complete lifecycle: install, configure, service state management
(started/stopped/restarted), and a `monitor` action that translates an engine-neutral
`monitoring_spec` (declared by any product role) into Prometheus blackbox exporter
probe targets and alerting rules.

Selectable by the `monitoring_stack` dispatcher as `mon_type: prometheus`.

## Requirements

- **Ansible**: 2.15 or later
- **Collections**: `ansible.builtin` only (no additional collections required)
- **System**: RHEL 9, Rocky Linux 9, or AlmaLinux 9
- **Network**: Internet access for binary download from GitHub, or pre-staged
  binaries at the expected paths
- **Credentials**: None required for binary install; `become: true` is used for
  system-level tasks (user creation, systemd units, binary placement)

## Role Variables

| Variable | Default | Description |
|---|---|---|
| `action` | `install` | Action to perform (`install`, `configure`, `started`, `stopped`, `restarted`, `monitor`) |
| `prometheus_role` | `server` | Component to manage: `server` (Prometheus + Alertmanager) or `node_exporter` |
| `prometheus_execute` | `false` | Dry-run gate — `false` reports intent without writing files or downloading binaries |
| `prometheus_version` | `2.53.0` | Prometheus release to install (GitHub tag, without `v` prefix) |
| `prometheus_port` | `9090` | Port Prometheus listens on |
| `prometheus_data_dir` | `/var/lib/prometheus` | TSDB data directory |
| `prometheus_config_dir` | `/etc/prometheus` | Prometheus configuration directory |
| `prometheus_retention_time` | `15d` | TSDB retention period |
| `prometheus_manage_service` | `true` | Whether to manage the systemd service; set `false` in containers |
| `prometheus_alertmanager_enabled` | `true` | Co-install Alertmanager alongside Prometheus |
| `prometheus_alertmanager_port` | `9093` | Port Alertmanager listens on |
| `prometheus_alertmanager_version` | `0.27.0` | Alertmanager release to install |
| `prometheus_eda_webhook_url` | `""` | EDA controller webhook URL for Alertmanager |
| `prometheus_eda_webhook_enabled` | `false` | Wire the EDA webhook receiver into Alertmanager config |
| `prometheus_scrape_targets` | `[]` | List of scrape job dicts (`job_name` + `targets`) added to prometheus.yml |
| `prometheus_node_exporter_version` | `1.8.1` | node_exporter release to install |
| `prometheus_node_exporter_port` | `9100` | Port node_exporter listens on |
| `prometheus_user` | `prometheus` | System user the Prometheus server process runs as |
| `prometheus_group` | `prometheus` | System group for the Prometheus server process |
| `prometheus_alertmanager_config_dir` | `/etc/alertmanager` | Alertmanager configuration directory |
| `prometheus_alertmanager_data_dir` | `/var/lib/alertmanager` | Alertmanager data directory |
| `prometheus_arch` | computed | CPU arch string for release tarballs (`amd64`, `arm64`); derived from `ansible_architecture` |
| `prometheus_binary_checksum` | `""` | SHA-256 checksum for Prometheus archive; empty skips verification |
| `prometheus_alertmanager_checksum` | `""` | SHA-256 checksum for Alertmanager archive |
| `prometheus_node_exporter_checksum` | `""` | SHA-256 checksum for node_exporter archive |
| `prometheus_scrape_interval` | `15s` | Global scrape interval written into prometheus.yml |
| `prometheus_evaluation_interval` | `15s` | Global rule evaluation interval |
| `prometheus_alertmanager_group_wait` | `30s` | Alertmanager: how long to buffer before first notification |
| `prometheus_alertmanager_group_interval` | `5m` | Alertmanager: wait before second notification for same group |
| `prometheus_alertmanager_repeat_interval` | `4h` | Alertmanager: wait before re-sending a still-firing alert |
| `prometheus_node_exporter_user` | `nobody` | User the node_exporter process runs as |
| `prometheus_blackbox_host` | `localhost` | Hostname of the blackbox exporter for relabelling |
| `prometheus_blackbox_port` | `9115` | Port the blackbox exporter listens on |
| `monitoring_spec` | `[]` | Engine-neutral service monitoring requests (shared interface with monitoring_stack) |
| `monitoring_spec_product` | `ansible` | Filters which monitoring_spec entries this role processes |

## Inventory Wiring

Place Prometheus server hosts in a `prometheus_hosts` group and node_exporter hosts
in an `app_servers` (or equivalent) group. A minimal `group_vars` layout:

```
inventories/
  prod/
    group_vars/
      prometheus_hosts/
        vars.yml       # prometheus_* knobs, prometheus_execute: true
        vault.yml      # any secrets (e.g. webhook tokens)
      app_servers/
        vars.yml       # prometheus_role: node_exporter, prometheus_execute: true
```

`group_vars/prometheus_hosts/vars.yml` example:

```yaml
action: install
prometheus_role: server
prometheus_execute: true
prometheus_scrape_targets:
  - job_name: node
    targets: "{{ groups['app_servers'] | map('extract', hostvars, 'ansible_host') | map('regex_replace', '$', ':9100') | list }}"
```

Pin checksums in inventory for tamper-resistant production installs:

```yaml
prometheus_binary_checksum: "e1f4a38c1b40b08d32d6a7e12eb0bd5e0cf6f2c1..."
prometheus_alertmanager_checksum: "8f4a1b..."
prometheus_node_exporter_checksum: "c2d9e1..."
```

## Use Cases

### Standalone server install

```yaml
- hosts: monitoring_hosts
  roles:
    - role: prometheus
      vars:
        action: install
        prometheus_role: server
        prometheus_execute: true
        prometheus_scrape_targets:
          - job_name: node
            targets:
              - "web-01.example.com:9100"
              - "db-01.example.com:9100"
```

### Standalone node_exporter install

```yaml
- hosts: app_servers
  roles:
    - role: prometheus
      vars:
        action: install
        prometheus_role: node_exporter
        prometheus_execute: true
```

### Configure and start Prometheus

```yaml
- hosts: monitoring_hosts
  tasks:
    - name: Configure Prometheus
      ansible.builtin.include_role:
        name: prometheus
      vars:
        action: configure
        prometheus_role: server
        prometheus_execute: true

    - name: Start Prometheus services
      ansible.builtin.include_role:
        name: prometheus
      vars:
        action: started
        prometheus_role: server
```

### Via monitoring_stack orchestrator

```yaml
- hosts: monitoring_hosts
  roles:
    - role: monitoring_stack
      vars:
        mon_type: prometheus
        action: install
        prometheus_execute: true
```

### Monitor action — translate monitoring_spec to Prometheus config

```yaml
- hosts: prometheus_hosts
  roles:
    - role: prometheus
      vars:
        action: monitor
        prometheus_execute: true
        monitoring_spec: "{{ nagios_monitoring_spec }}"
        monitoring_spec_product: nagios
```

## Testing

```bash
cd roles/prometheus && molecule test          # standalone, independent of any dispatcher
```

### Molecule test results

| Scenario | Platform | Status |
|---|---|---|
| default | UBI9 ubi-init (prometheus-server, prometheus-node) | **PASS** — all 8 phases green; verify HTTP 200 on :9090/:9093/:9100; prometheus.yml assert ok; idempotence confirmed (changed=0). Register: `prometheus-tier2-001` (2026-08-13) |

### Bugfixes

| Bug | File | Description |
|---|---|---|
| BUG-021 | `meta/main.yml` | Galaxy tag `node_exporter` contained underscore — renamed to `nodeexporter` |
| BUG-019 | `molecule/default/molecule.yml` | `ansible_host: localhost` in provisioner host_vars broke Docker connection plugin (exec'd into "localhost" container) |
| BUG-020 | `molecule/default/verify.yml` | URI checks used `localhost` — unreachable from EE network namespace; changed to `host.containers.internal` |
| BUG-022 | `molecule/default/molecule.yml` | `become: true` on already-root ubi-init container called absent `sudo`; suppressed with `ansible_become: false` |

Full root causes: `BUGFIXES.md` in the orchestration repo (BUG-019 through BUG-022).

## Support / License

- **Platforms**: RHEL 9, Rocky Linux 9, AlmaLinux 9
- **License**: MIT

## Related Information

- Depth doc: `docs/prometheus.md` — internals, workflows, monitor action contract
- Firewall reference: `docs/firewall.md` — ports, ICMP policy, egress filtering
- [Prometheus documentation](https://prometheus.io/docs/prometheus/latest/getting_started/)
- [Alertmanager documentation](https://prometheus.io/docs/alerting/latest/alertmanager/)
- [node_exporter documentation](https://prometheus.io/docs/guides/node-exporter/)
- `monitoring_stack` orchestrator role — selects this role as `mon_type: prometheus`
- `nagios` product role — sibling monitoring engine implementing the same `monitoring_spec` contract
