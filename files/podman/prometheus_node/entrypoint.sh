#!/bin/bash
# prometheus_node substrate entrypoint.
# Generates SSH host keys, seeds root's authorized_keys from SSH_AUTHORIZED_KEY,
# then runs sshd in the foreground.
# node_exporter starts as a user process via the role (no systemd in container).
set -euo pipefail

ssh-keygen -A

mkdir -p /root/.ssh
chmod 700 /root/.ssh
echo "${SSH_AUTHORIZED_KEY:?SSH_AUTHORIZED_KEY env required}" > /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys

mkdir -p /run/sshd

exec /usr/sbin/sshd -D -e
