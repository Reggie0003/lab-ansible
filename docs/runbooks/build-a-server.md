# Runbook: build a new RHEL server (Kickstart + Ansible)

**When:** a new server, or rebuilding one on new hardware.
**Time:** about 15 minutes, mostly waiting.
**Needs:** the Proxmox web page, controlnode, reponode running.

## 1. Make its Kickstart file (controlnode)

1. Add the server to `ks_servers` in `playbooks/kickstart.yml`:
   `- { name: <server>, ip: 192.168.1.<x> }`
2. Check the address is free (no replies): `ping -c 2 192.168.1.<x>`
3. Generate and validate:

        ansible-playbook playbooks/kickstart.yml
        ksvalidator -v RHEL9 ~/ks/generated/<server>.cfg

4. Put it on reponode for the install:

        ansible reponode -b -m file -a "path=/var/www/html/ks state=directory mode=0755"
        ansible reponode -b -m copy -a "src=~/ks/generated/<server>.cfg dest=/var/www/html/ks/ mode=0644"
        curl -s http://192.168.1.170/ks/<server>.cfg | head -3

## 2. Create the VM (Proxmox web page)

Click **Create VM**, then:

- **General:** name `<server>`
- **OS:** the RHEL 9 ISO (uploaded once to `local` storage), type Linux
- **System:** tick **Qemu Agent**
- **Disks:** SCSI, VirtIO SCSI single, on `local-lvm`, size per the sizing table
- **CPU:** type **host**, cores per the sizing table
- **Memory:** per the sizing table
- **Network:** bridge **vmbr0**, model **VirtIO**

Note the VM ID.

## 3. Install

1. Start the VM and open **Console**.
2. At the boot menu, highlight **Install Red Hat Enterprise Linux 9** and press **e** (or **Tab**).
3. At the end of the line starting `linux`, add: `inst.ks=http://192.168.1.170/ks/<server>.cfg`
4. Press **Ctrl+X**. The install runs and reboots by itself.

## 4. Hand over to Ansible (controlnode)

1. `ssh admin@192.168.1.<x>` works with no password.
2. Add the server to `inventory/hosts.ini` in the right group.
3. Configure it: `ansible-playbook site.yml --limit <server> --diff`
4. Run it again: `changed=0` means it is fully configured.

## 5. Clean up

- Remove the Kickstart file from reponode, because it contains a password hash:
  `ansible reponode -b -m file -a "path=/var/www/html/ks/<server>.cfg state=absent"`
- Snapshot the new VM in Proxmox and name it `built`.

## If it goes wrong

- **The install stops and asks a question:** a Kickstart setting is missing or misspelled. Press Ctrl+Alt+F1 to read the installer's error, fix the template, and run `ksvalidator`.
- **It can't fetch the file:** check the `curl` in step 1.4 works, and that the boot line has no typo.
- **SSH asks for a password:** the `sshkey` line did not apply. From the console, check `/home/admin/.ssh/authorized_keys` on the new server.
