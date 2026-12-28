#!/usr/bin/env bash
set -uo pipefail
printf '%s\n' '=== Dealer HCR units ==='
systemctl status 'dealer-hcr-*.service' --no-pager --full 2>/dev/null || true
printf '%s\n' '=== Listeners / SSH ==='
ss -ltnp | grep -E 'hcr-server|:22[[:space:]]' || true
printf '%s\n' '=== Logs ==='
journalctl -u 'dealer-hcr-*.service' -n 50 --no-pager 2>/dev/null || true
