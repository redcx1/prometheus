# prometheus — depth doc

## Architecture

The `prometheus` role automates three co-located components:

- **Prometheus server** — TSDB time-series database + HTTP query/alert engine
- **Alertmanager** — deduplication, grouping, routing, and EDA webhook delivery
- **node_exporter** — per-host Linux metrics scrape agent (separate play/group)

All three are installed from pre-built static Go binaries (GitHub releases). No package repository, no compilation, no subscription required.

## Binary install rationale

Prometheus is not in RHEL AppStream. Using the upstream binary avoids adding an
untrusted third-party package repository to managed hosts, keeps the install
offline-capable (once cached), and pins the exact version.

## Scrape config wiring

Add hosts to `prometheus_scrape_targets` in inventory:

```yaml
prometheus_scrape_targets:
  - job_name: node
    targets:
      - "web-01.example.com:9100"
      - "db-01.example.com:9100"
```

## monitor action contract

The `monitor` action translates an engine-neutral `monitoring_spec` (declared in
`defaults/main.yml` of any product role) into native Prometheus configuration:

| monitoring_spec kind | Prometheus output |
|---|---|
| `http` | blackbox exporter probe — `http_2xx` module |
| `tcp` | blackbox exporter probe — `tcp_connect` module |
| `ping` | blackbox exporter probe — `icmp` module |
| `systemd` | alerting rule — `node_systemd_unit_state` expression |
| `process` | alerting rule — `node_procs_running` expression |

Rendered to:
- `/etc/prometheus/conf.d/blackbox_targets.yml` — probe scrape_configs
- `/etc/prometheus/rules/<product>.yml` — alert rules

## Day-2 operations

- **Retention tuning**: adjust `prometheus_retention_time` in inventory; re-run `action: configure`.
- **New scrape targets**: add to `prometheus_scrape_targets`; re-run `action: configure`.
- **Alertmanager routing**: extend `alertmanager.yml.j2` or override via inventory; re-run `action: configure`.

## Security posture

- No package repository added to managed hosts
- Binary verified by SHA256 (future: add `prometheus_binary_checksum`)
- Prometheus runs as dedicated non-login `prometheus` user
- ICMP hardening: CIS RHEL 9 v2.0.0 / ISM-1521 (echo-request rate-limit, redirect/timestamp/address-mask DROP)
- Egress deny-list (SMTP/Telnet) at `security_level: secret` and above
