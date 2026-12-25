# Troubleshoot network on Ubuntu

Find why wifi or cable doesn't work, for example after an upgrade.

## Quick start

With bash-fwk installed (see the [README](../../README.md)) :

```
sysnet
```

It checks everything from the driver to the internet, and prints the fix for each problem. It **changes nothing** and needs neither internet nor `sudo`.

| Mark | Meaning |
|---|---|
| `[OK]` | Works |
| `[KO]` | Problem, followed by the fix (`=>`) |
| `[--]` | Information only |

**Fix the first `[KO]`, then run `sysnet` again** : it often causes the next ones.

### The computer is offline and doesn't have `sysnet`

Copy the file `scripts/Linux/ext_ubuntu` to a USB stick from another computer. Then open a terminal in the USB folder :

```
source ./ext_ubuntu
sysnet
```

## Step by step

Each check can also run alone, in this order :

| Command | Question |
|---|---|
| `sysnetdriver` | Does each network card have a driver? |
| `sysneteth` | Is the cable detected? |
| `sysnetwifi` | Is wifi blocked or disconnected? |
| `sysnetmgr` | Does NetworkManager run, and manage the cards? |
| `sysnetping` | Do the router, internet and DNS answer? |

## Common problems

### Wifi AND cable are lost after an upgrade

The new kernel probably came without its drivers. `sysnetdriver` shows :

```
[KO] Realtek RTL8111/8168/8411 ... : no driver in this kernel
[KO] Realtek RTL8723BE ... : no driver in this kernel
```

Don't run `apt autoremove` or `inst_clean` before it is fixed : they can remove the old kernel that still works.

**1. Note the version of the broken kernel**

```
uname -r
```

**2. Start the previous kernel**

Reboot and hold `Shift` (or tap `Esc`) to open the boot menu. Choose **Advanced options for Ubuntu**, then the older version, without "recovery mode".

**3. Install the missing drivers**

Replace `VERSION` with the one noted in step 1 :

```
sudo apt update
sudo apt install linux-modules-extra-VERSION
```

**4. Reboot normally**, then check with `sysnet`.

### No older kernel works

Bring the drivers with a USB stick. On the broken computer, print the files to download :

```
apt-get install --print-uris linux-modules-extra-$(uname -r)
```

Download each `.deb` link from another computer and copy them to a folder of the broken one. If a link no longer exists, search the package on [packages.ubuntu.com](https://packages.ubuntu.com). The version must be exactly the same.

Open a terminal in this folder :

```
sudo apt install ./*.deb
sudo reboot
```

Sharing the connection of a phone by USB can also work, unless its driver is missing too.

### The driver is installed but not used

Load it, with the name given by `sysnetdriver` :

```
sudo modprobe r8169
```

If it fails, read the reason :

```
sudo dmesg | grep -i r8169
```

Also check that it is not disabled :

```
grep -r r8169 /etc/modprobe.d
```

### Wifi is blocked

- **By software** : `sudo rfkill unblock wifi`
- **By hardware** : use the wifi switch or key of the computer, or enable it in the BIOS

### NetworkManager is not running

```
sudo systemctl enable --now NetworkManager
journalctl -u NetworkManager -b -e   # if it fails
```

### A card is "ignored by NetworkManager" (unmanaged)

```
sudo nmcli device set INTERFACE managed yes
```

If it comes back after a reboot, look for the card in `/etc/network/interfaces` and `/etc/netplan`.

### Internet works but websites don't open

DNS doesn't answer. Restart it :

```
sudo systemctl restart systemd-resolved
resolvectl status   # which DNS server is used?
```

### Some packages are half installed

The upgrade was interrupted. Finish it :

```
sysfix
```

## Go further

```
lspci -nnk | grep -iA3 -E "network|ethernet"   # cards & drivers
ip address                                     # interfaces & IP
nmcli device                                   # state in NetworkManager
hdnetwork                                      # hardware details
```
