#!/bin/bash
# prometheus substrate entrypoint.
# Generates SSH host keys, seeds root's authorized_keys from SSH_AUTHORIZED_KEY,
# then runs sshd in the foreground.
# prometheus_manage_service: false — the role starts prometheus as a user process,
# not via systemd, which is not available in this container.
set -euo pipefail

ssh-keygen -A

mkdir -p /root/.ssh
chmod 700 /root/.ssh
echo "${SSH_AUTHORIZED_KEY:?SSH_AUTHORIZED_KEY env required}" > /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys

# sshd privilege-separation directory required when calling sshd directly.
mkdir -p /run/sshd

exec /usr/sbin/sshd -D -e
