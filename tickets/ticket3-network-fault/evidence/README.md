# Evidence index

| File | What it proves |
|---|---|
| linux-01-baseline-ip-route.png | Before the fault: the Linux guest had `default via 192.168.134.2`. |
| linux-02-baseline-netplan.png | Before the fault: netplan had only `dhcp4: true` and `dhcp6: true`. |
| linux-03-broken-ping-unreachable.png | The symptom: `ping google.com` gives `Network is unreachable`. |
| linux-04-broken-ip-route-no-default.png | The finding: no `default` line in `ip route`. |
| linux-05-gateway-ping-ok.png | The gateway answers, so layers 1 and 2 are fine and only the default route is missing. |
| linux-06-broken-netplan-use-routes-false.png | The cause: `use-routes: false` under dhcp4-overrides and dhcp6-overrides. |
| linux-07-fixed-ip-route-proto-dhcp.png | After restoring the config: the default route is back, learned by DHCP (`proto dhcp`), not added by hand. |
| linux-08-after-reboot-ip-route.png | After `sudo reboot`: the default route is still there, so the fix survives a restart. |
| linux-final-state.txt | Text output of the fixed Linux guest: addresses, routes, both pings, and the restored netplan file. |
| windows-01-baseline-ipconfig-all.png | Before the fault: Ethernet0, DHCP, gateway and DNS both 192.168.134.2. |
| windows-diagnosis.txt | The real CMD session on Windows, as text: names fail, IP works, DNS 192.0.2.1 found, fixed, names work. |
| windows-second-person.txt | A second person (a classmate, on his own Windows computer) repeated the fix independently: DNS set to 192.0.2.1, IP works but names fail, `source=dhcp` restores names. |

Screenshots are used only for the broken Linux states, where the text was not saved at the time; everything from the fixed states is text.
