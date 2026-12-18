# Incident: rolling patch stopped by a failed health check

**Date:** 2026-12-17
**Impact:** two servers left unpatched until the fix. No outage.

## Symptom
The first real run of `playbooks/patch.yml` patched backupnode and reponode,
then failed on reponode with `HTTP 403 Forbidden` at `http://localhost/`.
zabbixnode and nfsnode were not touched.

## Investigation
- The failed task was the web health check, not the update itself.
- reponode's updates had installed cleanly, and Apache was running.
- `curl http://localhost/` on reponode also returned 403.

## Cause
The playbook checked the same URL on every web server. reponode serves a
package mirror, not a website, so Apache has no page at `/` and refuses it.
The server was healthy; the check was wrong for that server.

## Fix
Gave each server its own check address in `inventory/host_vars/<server>.yml`:

| Server | health_url |
|---|---|
| webnode, backupnode | `http://localhost/` |
| reponode | `http://localhost/BaseOS/repodata/repomd.xml` |
| zabbixnode | `http://localhost/zabbix/` |
| nfsnode | none (check skipped) |

After `ansible-lint` and a `--check --diff` dry run, the real run finished with
`failed=0` on all five servers. A second run showed `changed=0` everywhere.

## Prevention
- `serial: 1` with `max_fail_percentage: 0` worked as intended: one failure
  stopped the rollout before it reached the other servers.
- Every new server gets a `health_url` that tests what it actually serves.
- Always dry run first with `--check --diff`.
