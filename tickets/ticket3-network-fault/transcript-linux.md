# Transcript: Linux (lab01-ubuntu, Ubuntu 26.04, bash)

Date: 2026-12-09. Interface `ens33`, DHCP network 192.168.134.0/24, gateway 192.168.134.2.

> The fault was injected by me (see README, section 2). The "before" state was recorded first, then the fault was applied, then I diagnosed it starting from the complaint: "the internet does not work".

## Diagnosis

| Command | Expected | Got | Concluded |
|---|---|---|---|
| `ping -c 2 google.com` | reply | `ping: connect: Network is unreachable` | This is not a DNS message (DNS says "Temporary failure in name resolution"). The system has no path out at all. Suspect interface or routing. |
| `ip addr` | `ens33` UP with a 192.168.x.x address | `ens33` UP, `192.168.134.129/24`, `dynamic` | **Dead end:** interface is up and DHCP answered. The fault is not here. |
| `ip route` | a line `default via 192.168.134.2` | only `192.168.134.0/24` and `192.168.134.2`; **no default line** | Found it: no default route. Anything outside the local subnet has nowhere to go. |
| `ping -c 2 192.168.134.2` | reply from the gateway | reply, 0.39 to 0.53 ms | Gateway is reachable, so layers 1 and 2 are fine. The system just has not been told to use it. |
| `sudo ip route add default via 192.168.134.2` | route appears | no output | Temporary fix, only to test the idea. |
| `ping -c 2 8.8.8.8` | reply | reply, 104 to 106 ms | Idea confirmed. But this will not survive a reboot or `netplan apply`. |
| `sudo cat /etc/netplan/00-installer-config.yaml` | `dhcp4: true`, nothing else | `dhcp4-overrides: use-routes: false` and the same for `dhcp6` | The actual cause: DHCP is told to ignore the routes it hands out, including the gateway. |
| `sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml` | file restored | no output | Back to the original config. |
| `sudo netplan apply` | no errors | no output | Applied. |
| `ip route` | `default via 192.168.134.2` | present, `proto dhcp` | Fixed by DHCP itself, not by a manual route. |
| `ping -c 2 google.com` | reply | reply, 100 to 101 ms | Names and internet work. |
| `sudo reboot`, then `ip route` | default route still there | present | The fix survives a reboot. |

## Mistakes made while preparing (not part of the diagnosis, but they happened)

| Command | Got | What it was |
|---|---|---|
| `cat /etc/netplan/00-installer-config.yaml` | `Permission denied` | netplan files are root-only; needed `sudo`. |
| first attempt to inject the fault (only `dhcp4-overrides`) then `sudo netplan apply` | `ERROR: networkd requires that use-routes has the same value in both dhcp4_overrides and dhcp6_overrides` | netplan validates IPv4 and IPv6 overrides together. Added the IPv6 block too. Nothing was applied by the failed run. |
| `sudo apt install -y openssh-server` | `dpkg was interrupted, you must manually run 'sudo dpkg --configure -a'` | an earlier install had been cut off. Ran the suggested command, then the install worked. Needed only to copy text evidence out of the VM. |
| several multi-line pastes into the VM console | commands glued together | the VM console has no clean paste, so commands were typed one at a time. |
