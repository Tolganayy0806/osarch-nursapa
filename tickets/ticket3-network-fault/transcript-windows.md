# Transcript: Windows (lab02-win11, Windows 11, CMD)

Date: 2026-12-09. Adapter `Ethernet0`, DHCP network 192.168.134.0/24, gateway and DNS 192.168.134.2.

> The fault was injected by me (see README, section 2). The "before" state was recorded first. The fault here is of a different kind from the Linux one, on purpose.

## Diagnosis

| Command | Expected | Got | Concluded |
|---|---|---|---|
| `ping -n 2 google.com` | reply | `Ping request could not find host google.com. Please check the name and try again.` | The name was not resolved. Either DNS is broken or there is no network at all; one ping cannot tell which. |
| `ping -n 2 8.8.8.8` | reply if the network is alive | reply, 103 to 123 ms, 0% loss | Network and routing are fine. Only turning names into addresses is broken. This is the opposite of the Linux machine. |
| `ipconfig /all \| findstr /i "DNS Servers"` | `192.168.134.2` (as before) | `192.0.2.1` | The actual cause: a DNS server that does not exist is configured. |
| `netsh interface ip set dns name="Ethernet0" source=dhcp` | DNS comes from DHCP again | no output | Fix: stop pinning DNS by hand. |
| `ipconfig /all \| findstr /i "DNS Servers"` | `192.168.134.2` | `192.168.134.2` | DNS is back to the DHCP value. |
| `ping -n 2 google.com` | reply | `142.251.13.139`, 102 to 110 ms, 0% loss | Fixed. `source=dhcp` is stored in the adapter settings, so it persists. |

## Before the fault (state recorded first)

| Command | Got |
|---|---|
| `ipconfig /all` | Ethernet0, DHCP enabled, IPv4 `192.168.134.131`, gateway `192.168.134.2`, DNS `192.168.134.2` (screenshot `windows-01-baseline-ipconfig-all.png`) |
| `ping -n 2 google.com` | reply from `142.251.13.100`, 0% loss |

## Mistakes made while preparing (not part of the diagnosis)

| Command | Got | What it was |
|---|---|---|
| `netsh interface ip set dns name="Ethernet0" static 192.0.2.1` in a normal CMD | `The requested operation requires elevation (Run as administrator).` | needed an administrator prompt. |
| the same command in an administrator CMD | `The configured DNS server is incorrect or does not exist.` | netsh checks that the server answers; `192.0.2.1` does not exist, which is the point. The setting was still applied (confirmed later by `ipconfig`). |
| a retyped command glued to `ping -n 2 google.com` | `The syntax supplied for this command is not valid.` | typing error; nothing changed. |
