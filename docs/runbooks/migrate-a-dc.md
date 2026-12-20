# Runbook: migrate a domain controller (zero downtime)

Used Dec 20, 2026 to move homelab-dc.local from dc-homelab (VMware on the
laptop) to dc-homelab2 (Proxmox VM 106). Pattern: add, move roles, retire.
Run `hostname` before every risky command.

## 1. Before you start
On the existing DC:

    dcdiag /q                     # must be clean; you'd copy its problems
    (Get-ADDomain).DomainMode     # 2016 level is fine for Server 2022

## 2. Build the new server
- Proxmox: SATA disk, Intel E1000 NIC (no extra drivers needed).
- ISO: Windows Server 2022 *SERVER_EVAL* (not the LOF_PACKAGES add-on disc).
- Static IP, DNS pointed at the existing DC, rename, reboot:

      New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 192.168.1.166 -PrefixLength 24 -DefaultGateway 192.168.1.1
      Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 192.168.1.167
      Rename-Computer -NewName dc-homelab2 -Restart

## 3. Promote as an additional DC

    Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
    Install-ADDSDomainController -DomainName homelab-dc.local -InstallDns -Credential (Get-Credential Administrator@homelab-dc.local)

Save the DSRM password in the password manager first.

## 4. Verify before going further

    Get-ADDomainController -Filter * | Select Name, IPv4Address, IsGlobalCatalog
    repadmin /replsummary         # 0 failures
    Get-SmbShare                  # SYSVOL and NETLOGON present

## 5. Move roles and time

    Move-ADDirectoryServerOperationMasterRole -Identity dc-homelab2 -OperationMasterRole 0,1,2,3,4 -Confirm:$false
    netdom query fsmo
    w32tm /config /manualpeerlist:"time.windows.com,0x8" /syncfromflags:manual /reliable:yes /update
    Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 192.168.1.167,127.0.0.1

## 6. Retire (or recycle) the old DC
On the OLD DC only (check `hostname`):

    Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString "New local admin password")

To re-promote it as a backup DC, first fix its DNS (IPv6 is left as ::1):

    Set-DnsClientServerAddress -InterfaceAlias Ethernet0 -ServerAddresses 192.168.1.166
    netsh interface ipv6 delete dnsservers "Ethernet0" all
    ipconfig /flushdns

## Gotchas found
- **Tailscale on a DC:** it registers its 100.x address in AD DNS, and the
  DNS server adds a static record for every listening address. Fix on each DC:

      Set-DnsClient -InterfaceAlias Tailscale -RegisterThisConnectionsAddress $false
      dnscmd /resetlistenaddresses <LAN IP>
      Restart-Service DNS
      tailscale up --unattended --accept-dns=false

- **RDP blocked after install:** network profile is Public until domain join:

      Set-NetFirewallRule -DisplayGroup "Remote Desktop" -Enabled True -Profile Any

- **Remote repadmin error 110:** WinRM double-hop, not a replication fault.
