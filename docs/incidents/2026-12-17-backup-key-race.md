# Incident: backup key lost to parallel writes

**Date:** 2026-12-17
**Impact:** zabbixnode could not reach the backup target until the fix. Found
during testing, before any backups depended on it.

## Symptom
`playbooks/backup-target.yml` reported `changed` and `failed=0` for all four
servers. Testing each key afterwards, three logged in to nfsnode over SFTP, but
zabbixnode got `Permission denied (publickey)`.

## Investigation
- `cat /home/backup/.ssh/authorized_keys` on nfsnode showed three keys, not four.
- The run's `--diff` output showed zabbixnode's write and webnode's write both
  starting from an empty file (`@@ -0,0 +1 @@`).

## Cause
The key task used `delegate_to: nfsnode`, so all four servers ran it at the same
time against one file on one host. Each read the file, added its key and saved.
webnode saved after zabbixnode, from a copy that never had zabbixnode's key.

## Fix
Added `throttle: 1` to the task so the writes happen one at a time, then reran.
Only zabbixnode's key changed. All four keys then passed an SFTP login test.

In the same run, the `backup` user was locked to SFTP with
`Match User backup` / `ForceCommand internal-sftp`, validated with `sshd -t`
before saving. A command login now returns "This service allows sftp
connections only."

## Prevention
- "changed" means a task ran, not that its result survived. Test the outcome.
- Any task delegated to one host from many hosts that edits a shared file
  gets `throttle: 1`.
- Finish every access change with a test from each client.
