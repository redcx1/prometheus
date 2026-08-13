# prometheus — firewall reference

## Ports

| Port | Protocol | Service | Direction |
|---|---|---|---|
| 9090 | TCP | Prometheus HTTP UI and API | Inbound |
| 9093 | TCP | Alertmanager HTTP API | Inbound |
| 9100 | TCP | node_exporter metrics | Inbound |
| 22   | TCP | SSH management (rate-limited by rich_rule) | Inbound |

## ICMP policy (CIS RHEL 9 v2.0.0 / ISM-1521)

| Type | Action |
|---|---|
| echo-request | Accept <= 10/s, DROP excess |
| redirect | DROP |
| timestamp-request | DROP |
| timestamp-reply | DROP |
| address-mask-request | DROP |

## Egress filtering (security_level: secret / top_secret)

| Port | Protocol | Reason |
|---|---|---|
| 25 | TCP | Anti-relay (ASD ISM-0568) |
| 23 | TCP | Cleartext credential exposure (ISM-1384) |

## Zone recommendations

Run Prometheus and Alertmanager in a dedicated monitoring zone with inbound access
restricted to the monitoring management CIDR. Expose node_exporter (9100) to the
Prometheus server CIDR only — not to the public zone.
