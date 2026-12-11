# Ticket 3 — The intern cannot see the shared folder

## 1. What was asked

```
From: Madina S. (Accounts)
Subject: internet not working on the new machines

The intern cannot open the shared folder and says the internet is
broken. I checked on my machine and everything is fine. Both new
computers have the problem. It was working on Friday. Please fix
today, we have reporting.
```

## 2. What was actually needed

**Two different complaints in one.** "Cannot open the shared folder" and "the internet is broken" are not the same problem. A shared folder is usually reached over the local network by a name (`\\server\share`) or an address, and may not need the internet at all. I treated them as two symptoms to test separately: the local network, the internet by IP address, and the internet by name.

**"Both new computers have the problem" hides that there are two faults.** The two machines run different operating systems, and I found two different faults, one per machine: a missing default route on Linux, a wrong DNS server on Windows. Assuming one common cause would have sent me looking for the same thing twice. Madina's wording ("the problem") is wrong in the singular.

**"I checked on my machine and everything is fine" is not evidence.** Her computer is old and may have been configured differently (for example with a fixed address, or already cached names). It tells me the office network and the internet connection work in general, which is useful: the fault is on the two new machines, not at the provider. I assumed that.

**What the request left out, and what I would have asked Madina:**
1. What exact message does the intern see, and on which of the two machines?
2. How is the shared folder opened: by name or by IP address? (This matters, because on Windows a broken DNS breaks names and leaves IP addresses working.)
3. What changed since Friday? New machines, a restart, a settings change, a network change?
4. Which operating system is each machine?

**What I assumed instead of an answer:** the fault is in the network configuration of each machine and was introduced by something done since Friday, not by the provider; and the fix must survive a restart, because "fix today" for a reporting deadline is no use if it disappears when the machine is switched off.

**Important disclosure about the test machines.** The brief says two faulty VMs are provided, but I did not find them in Canvas or in the files I was given. I did not have them, so I used my own two VMs, `lab01-ubuntu` and `lab02-win11`, and **injected the faults myself** after recording their working state. The instructor later answered another student in the course chat: "Each ticket is just a scenario. You are given the situation, and you need to fix it." This matches what I did: I recreated the situation and fixed it. It also means my diagnosis path is shorter and less lost than it would have been with unknown faults, and I did not find the faults "blind". I kept the real mistakes made during setup in the transcripts so the record is honest about that.

## 3. What I did

Method for both machines: record the working state first, inject a fault, then diagnose from the complaint using only the command line, moving from the bottom of the network stack upwards (interface, then address, then gateway, then outside by IP, then outside by name).

**Linux (bash)**, details in [transcript-linux.md](transcript-linux.md):

```
ping -c 2 google.com                       # Network is unreachable
ip addr                                    # fine: dead end
ip route                                   # no default route
ping -c 2 192.168.134.2                    # gateway answers
sudo ip route add default via 192.168.134.2   # temporary, to test the idea
sudo cat /etc/netplan/00-installer-config.yaml   # use-routes: false: the real cause
sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml
sudo netplan apply
ip route                                   # default via ... proto dhcp
sudo reboot                                # still there afterwards
```

**Windows (CMD)**, details in [transcript-windows.md](transcript-windows.md):

```
ping -n 2 google.com                       # could not find host
ping -n 2 8.8.8.8                          # works: only names are broken
ipconfig /all | findstr /i "DNS Servers"   # 192.0.2.1: wrong DNS
netsh interface ip set dns name="Ethernet0" source=dhcp
ping -n 2 google.com                       # works
```

**Decisions and alternatives:**
- **Linux, manual route vs fixing netplan.** `ip route add` fixes the symptom in one second, but it is stored only in memory and is lost on restart. I used it only to prove the idea, then fixed the config file, because the request was to fix it for good.
- **Linux, restoring from a backup vs editing by hand.** I made a copy of the config before breaking it, then restored the copy. Editing by hand is faster for a one-line change, but a backup restores the exact known-good file and removes the chance of leaving a typo in a root-owned file.
- **Windows, `source=dhcp` vs setting DNS by hand to 8.8.8.8.** Typing a public DNS server would also make names work. But it would pin the machine to that server and bypass the office's own DNS, which in a real office is the one that knows the names of internal machines and shared folders. Returning to DHCP means the machine follows whatever the network gives it.
- **Order of checks: IP before name.** A failed `ping google.com` could mean two very different things. Pinging `8.8.8.8` first splits them in one command.

**Which shell made the search easier, and why.** Linux/bash: `ip route` prints the whole routing table in a few short lines and a missing `default` line is easy to see, and the config of the whole network is one readable file. Windows/CMD: `ipconfig /all` is long and mixes addresses, DNS, gateway and DHCP details in one screen, so I needed `findstr` to pick out the one line I wanted. For this kind of search the bash side was quicker to read, though both gave me what I needed.

**What did not work the first time:** the setup mistakes are listed at the end of both transcripts (a netplan config that needed IPv4 and IPv6 overrides together, a command typed in a non-administrator prompt, a broken package state that had to be repaired, and commands glued together by pasting).

## 4. Evidence

See [evidence/README.md](evidence/README.md) for one line per file. In short:
- [evidence/linux-final-state.txt](evidence/linux-final-state.txt): text, fixed Linux guest.
- [evidence/windows-diagnosis.txt](evidence/windows-diagnosis.txt): text, the Windows session from complaint to fix.
- `evidence/linux-0*.png`: screenshots of the broken Linux states and of the fix surviving a reboot.
- [evidence/windows-second-person.txt](evidence/windows-second-person.txt): a classmate repeated the Windows fix independently on his own computer (2026-12-11). Same fault, same symptom (IP works, names fail), same fix (`source=dhcp`). This is the check by a second person that I lacked before. His first attempts had mistakes (wrong adapter, name without quotes); I kept them in the file.

## 5. What I would do differently

- I recorded the broken Linux states as screenshots because I only decided to collect text later. Next time I would record the whole terminal session as text from the start (for example `script` on Linux, `Start-Transcript` in PowerShell), so every command and its output is saved without retyping.
- I injected both faults myself, so I knew what I was looking for. With a partner breaking the machines without telling me, the diagnosis would be a genuine search and the dead ends would be real.
- The Windows fix has now been repeated by a second person on his own computer; the Linux fix has not. I would ask for the same on Linux.
- I tested the reboot on Linux but not on Windows. On Windows I would restart and run `ipconfig /all` again, rather than relying on `source=dhcp` being persistent.
