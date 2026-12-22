# RHEL 9 + Ansible Home Lab

A fully automated home lab of six RHEL 9 servers and a Windows Server 2022 domain controller, managed entirely with Ansible from code in Git. One playbook (`site.yml`) configures the whole lab, and a run after a full power cycle reports **`changed=0 failed=0` on every Linux host**, which shows the running systems match the code.

**Skills:** Linux administration (RHEL 9), configuration management (Ansible roles, Vault, ansible-lint), networking (static IPs, bonding, firewalld, Tailscale), Windows/Active Directory automation over WinRM, monitoring and alerting (Zabbix 7.0), security hardening and testing (SELinux, OpenSCAP CIS Level 1, nmap).

---

## Architecture

| Host | IP | Role |
|---|---|---|
| controlnode | 192.168.1.168 | Ansible control node (RHEL 9.8 aarch64, on the Mac) |
| webnode | 192.168.1.169 | Primary Apache web server |
| reponode | 192.168.1.170 | Local package mirror (BaseOS and AppStream over HTTP) |
| zabbixnode | 192.168.1.171 | Zabbix 7.0 server: monitoring, web checks, alerts |
| backupnode | 192.168.1.172 | Standby Apache web server |
| nfsnode | 192.168.1.173 | NFS file share |
| dc-homelab | 192.168.1.167 | Windows Server 2022 domain controller (`homelab-dc.local`) |

- **Hosts:** Mac (Apple M2, VMware Fusion) runs controlnode; Windows PC (Intel i7, VMware Workstation) runs the other six VMs.
- **Network:** home LAN 192.168.1.0/24 with static addresses. Linux servers use NetworkManager active-backup bonds. controlnode has a NAT adapter for internet and a bridged adapter for the LAN.
- **Remote access:** Tailscale gives every machine a private 100.x address, so the lab is reachable from anywhere **without opening any router ports**.

## What it does

| Area | Implementation |
|---|---|
| Packages | Servers have no Red Hat subscription, so reponode mirrors the RHEL ISO and serves it over HTTP to the rest of the lab |
| Access | SSH key authentication (ed25519) for an `admin` user with passwordless sudo through `/etc/sudoers.d` |
| Secrets | Ansible Vault (`AES256`); the vault key file lives outside the repository and is in `.gitignore` |
| Security policy | firewalld allows only each group's services; SELinux `Enforcing` on every server |
| Web | Apache on two servers with security headers (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`), rolling updates with `serial: 1` |
| Windows | Domain controller managed over WinRM: health checks, AD user onboarding and offboarding |
| Monitoring | Zabbix agents on all seven hosts (autoregistration), website checks with outage alerts |
| Compliance | OpenSCAP CIS Level 1 baseline scan: **76.22%** on webnode (152 pass / 107 fail) as the starting point for hardening |
| Code quality | `ansible-lint` passes at the **production** profile (0 failures, 0 warnings across 50 files) |

## Roles

| Role | Purpose |
|---|---|
| `baseline` | Admin user, sudo and SSH key, plus time sync (chrony) and timezone on every Linux server |
| `firewall` | firewalld services per group; removes `cockpit` and `dhcpv6-client`, with a guard so `ssh` can never be removed |
| `selinux` | Keeps SELinux enforcing |
| `apache` | Installs and hardens Apache, with a restart handler |
| `zabbix_agent` | Zabbix agent on Linux servers |
| `zabbix_server` | Zabbix server, database and web front end |
| `zabbix_agent_windows` | Zabbix agent on the domain controller |
| `ad_users` | Creates AD users and skips anyone on the offboarded list |

## Repository layout

```
lab-ansible/
  ansible.cfg            inventory, roles path, vault key file
  site.yml               runs the whole lab in order
  inventory/hosts.ini    servers grouped by job
  inventory/group_vars/  per-group settings; all/vault.yml is encrypted
  playbooks/             one playbook per area
  roles/                 eight reusable roles
  reports/               scan output, kept out of Git
```

## How to run

```bash
cd ~/lab-ansible
ansible all -m ping                         # connectivity
ansible-lint                                # code checks
ansible-playbook site.yml --check --diff    # preview changes
ansible-playbook site.yml                   # apply
```

Every change is linted, previewed with `--check --diff`, applied, then committed.

## Security testing

An nmap assessment from a Kali VM (lab addresses only) found port **9090 (Cockpit)** open on the servers although nothing uses it. The fix went into the `firewall` role so it applies to every server and stays fixed, then the lab was verified again with `site.yml` (`changed=0`). A reported closed NFS port turned out to be a false positive caused by Kali's NAT adapter, confirmed from inside the LAN.

## Problems solved along the way

- **Frozen VMs:** CPU stall messages traced to Windows Memory Integrity forcing VMware into a slower mode; fixed by disabling the hypervisor and right-sizing the VMs.
- **Mixed architectures:** the Mac control node is aarch64, so it keeps its own local repo while the x86_64 servers use reponode.
- **DNS:** servers couldn't reach external repos until DNS was set on each connection.
- **Ansible config:** inventory wasn't found outside the project folder; fixed with a proper `ansible.cfg`.
- **Offboarding:** the original AD playbook would have re-enabled a user who had left; the role now filters out an offboarded list (`rejectattr`).

## Roadmap

- Rescan port 9090 from Kali to confirm it is now filtered
- `sysctl_hardening` role, then an OpenSCAP rescan to measure the improvement
- Zabbix email alerts
- Pin collection versions in `collections/requirements.yml`
- **Next project:** Wazuh SIEM on a new server, with agents deployed by an Ansible role and detections tested from Kali

---

A detailed step-by-step build record (49 steps with evidence screenshots) is kept alongside this project and is available on request.
