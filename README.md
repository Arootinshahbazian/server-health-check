# server-health-check

**One command to see if a Linux server is healthy**: load, memory and swap, disk space and inodes, key services, failed systemd units, OOM kills and SSL certificate expiry.

No agents, no dependencies beyond standard tools (`bash`, `awk`, `df`, `systemctl`, `openssl`).

```text
== web1.example.com — 2026-12-22 19:30:00
[OK]   Load (5 min) 0.42
[OK]   Memory 61% used
[OK]   Swap 0% used
[WARN] Disk / 88% used
[OK]   Service nginx running
[OK]   Service php8.2-fpm running
[OK]   No failed systemd units
[OK]   SSL example.com valid for 54 days
```

## Use

```bash
chmod +x health-check.sh
SSL_DOMAINS="example.com" ./health-check.sh
./health-check.sh -q        # only warnings
```

Settings are environment variables at the top of the script: `DISK_WARN`, `MEM_WARN`, `LOAD_WARN`, `SERVICES`, `SSL_DOMAINS`, `SSL_WARN_DAYS`.

The exit code is `0` when everything is fine and `1` when there is a warning, so it fits cron and monitoring tools.

## Get an email only when something is wrong

```cron
# /etc/cron.d/health-check — every 30 minutes
MAILTO=you@example.com
*/30 * * * * root SSL_DOMAINS="example.com" /opt/server-health-check/health-check.sh -q
```

With `-q`, cron only sends mail when there is output, which means only when something needs attention.

## Going deeper

When a check fails, these articles explain the next step:

- [Diagnosing a Slow Linux Server with vmstat](https://arootinshahbazi.com/en/vmstat-linux-server-slowness-en/)
- [Reading iostat -x to Spot a Slow Disk](https://arootinshahbazi.com/en/iostat-disk-latency-linux-en/)
- [Read dmesg: Disk Errors, OOM Kills and Network Drops](https://arootinshahbazi.com/en/linux-dmesg-kernel-messages-disk-oom/)
- [sysstat and sar: History for Past Slowdowns](https://arootinshahbazi.com/en/sysstat-sar-history/)
- [Simple Uptime and SSL Expiry Checks With curl, openssl and cron](https://arootinshahbazi.com/en/simple-uptime-ssl-expiry-checks-curl-openssl-cron/)

## License

MIT. Want your servers monitored? [arootinshahbazi.com/en/services](https://arootinshahbazi.com/en/services/)
