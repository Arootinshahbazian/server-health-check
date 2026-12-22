#!/usr/bin/env bash
# One-command health check for a Linux server: load, memory, disks, services and SSL expiry.
# Exit code: 0 = all OK, 1 = at least one warning (handy for cron or monitoring).
# Usage: ./health-check.sh [-q]     -q = print only warnings
set -u

# ---- Settings (override with environment variables) ----
DISK_WARN="${DISK_WARN:-85}"            # % used
INODE_WARN="${INODE_WARN:-85}"          # % used
MEM_WARN="${MEM_WARN:-90}"              # % used (excluding cache)
LOAD_WARN="${LOAD_WARN:-$(nproc)}"      # 5-min load above CPU count
SERVICES="${SERVICES:-nginx php8.2-fpm mariadb}"
SSL_DOMAINS="${SSL_DOMAINS:-}"          # e.g. "example.com shop.example.com"
SSL_WARN_DAYS="${SSL_WARN_DAYS:-14}"

QUIET=0; [ "${1:-}" = "-q" ] && QUIET=1
STATUS=0
ok()   { [ $QUIET -eq 1 ] || printf '[OK]   %s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*"; STATUS=1; }

echo "== $(hostname -f 2>/dev/null || hostname) — $(date '+%F %T')"

# Load
load5=$(awk '{print $2}' /proc/loadavg)
if awk -v l="$load5" -v m="$LOAD_WARN" 'BEGIN{exit !(l>m)}'; then
  warn "Load (5 min) $load5 > $LOAD_WARN"
else ok "Load (5 min) $load5"; fi

# Memory (MemAvailable already accounts for cache)
read -r total avail < <(awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{print t,a}' /proc/meminfo)
used=$(( (total-avail)*100/total ))
[ "$used" -ge "$MEM_WARN" ] && warn "Memory ${used}% used" || ok "Memory ${used}% used"
swap=$(awk '/SwapTotal/{t=$2}/SwapFree/{f=$2}END{if(t>0)print int((t-f)*100/t);else print 0}' /proc/meminfo)
[ "$swap" -ge 50 ] && warn "Swap ${swap}% used" || ok "Swap ${swap}% used"

# Disks and inodes (local filesystems only)
while read -r pct mnt; do
  p=${pct%\%}
  [ "$p" -ge "$DISK_WARN" ] && warn "Disk $mnt ${p}% used" || ok "Disk $mnt ${p}% used"
done < <(df -P -x tmpfs -x devtmpfs -x squashfs -x overlay | awk 'NR>1{print $5, $6}')
while read -r pct mnt; do
  p=${pct%\%}; [ "$p" = "-" ] && continue
  [ "$p" -ge "$INODE_WARN" ] && warn "Inodes $mnt ${p}% used" || true
done < <(df -Pi -x tmpfs -x devtmpfs -x squashfs -x overlay | awk 'NR>1{print $5, $6}')

# Services
for s in $SERVICES; do
  if systemctl list-unit-files "$s.service" >/dev/null 2>&1 && systemctl cat "$s" >/dev/null 2>&1; then
    systemctl is-active --quiet "$s" && ok "Service $s running" || warn "Service $s is NOT running"
  fi
done
failed=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | tr '\n' ' ')
[ -z "$failed" ] && ok "No failed systemd units" || warn "Failed units: $failed"

# Recent OOM kills
if dmesg -T 2>/dev/null | grep -qi 'killed process'; then
  warn "Kernel OOM killer has killed processes (dmesg -T | grep -i 'killed process')"
fi

# SSL expiry
for d in $SSL_DOMAINS; do
  end=$(echo | timeout 10 openssl s_client -servername "$d" -connect "$d:443" 2>/dev/null \
        | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  if [ -z "$end" ]; then warn "SSL $d: could not read certificate"; continue; fi
  days=$(( ( $(date -d "$end" +%s) - $(date +%s) ) / 86400 ))
  [ "$days" -lt "$SSL_WARN_DAYS" ] && warn "SSL $d expires in $days days" || ok "SSL $d valid for $days days"
done

exit $STATUS
