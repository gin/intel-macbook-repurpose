# intel-macbook-repurpose
When macOS for the Intel Macbook is no longer supported, dual boot to Ubuntu LTS, to exclusively use it for better security.

## Overview
1. [Prep partition for Linux](#prep-partition-for-linux)
2. [Prep bootloader](#prep-bootloader)
3. [Install Linux](#install-linux)
4. [Setup WiFi](#setup-wifi)
5. [Config ssh](#config-ssh)
6. [Setup laptop lid open-close behavior](#setup-laptop-lid-open-close-behavior)

## Prep partition for Linux
Check hardware and disk
```sh
system_profiler SPHardwareDataType
diskutil list
diskutil apfs list
```

Resized the macOS APFS container from terminal to create free disk space for Linux
```sh
sudo diskutil apfs resizeContainer disk1 250g
```

Created small FAT32 bootstrap partition for Linux installer assets
```sh
sudo diskutil addPartition disk0 FAT32 UBUNTUBOOT 4g
```

## Prep bootloader
Download a Linux distro (e.g. Ubuntu Server): https://ubuntu.com/download/server
Download rEFInd
```sh
brew install refind

# May have to restart Macbook and press Cmd-R while booting recovery's terminal to install.
sudo refind-install
```

Mount boot volume and copy `vmlinuz`, `initrd`, and Linux distro .iso to boot volume
```sh
hdiutil mount ubuntu-26.04-live-server-amd64.iso
diskutil mount /dev/disk0s5

cp /Volumes/Ubuntu*/casper/vmlinuz /Volumes/UBUNTUBOOT/
cp /Volumes/Ubuntu*/casper/initrd /Volumes/UBUNTUBOOT/
cp ubuntu-26.04-live-server-amd64.iso /Volumes/UBUNTUBOOT/
```

Mounted EFI partition and copy `vmlinuz`, `initrd`, and Linux distro .iso to boot volume
```sh
sudo diskutil mount disk0s1

cp /Volumes/Ubuntu*/casper/vmlinuz /Volumes/EFI/
cp /Volumes/Ubuntu*/casper/initrd /Volumes/EFI/
```

Edited rEFInd configuration
```sh
sudo vi /Volumes/EFI/EFI/refind/refind.conf
```

Append the following to the end of the config file
```
menuentry "Ubuntu Server Installer" {
    loader /vmlinuz
    initrd /initrd
    options "boot=casper iso-scan/filename=/ubuntu-26.04-live-server-amd64.iso noprompt noeject"
}
```

## Install Linux
Reboot and select "Ubuntu Server Installer" to install
```sh
sudo reboot
```

When at the partition selection step, go to terminal via help to create a new partition.
```sh
sudo parted /dev/nvme0n1

# Check what's the offset until free space (likely 304GB)
print free

# Use all the free space for the partition. Use swapfile for swap space later.
mkpart primary ext4 304GB 100%
quit
exit
```

Go back to installation screen.  
Select Custom partition.  
Select disk as boot disk. (EFI will show as selected)  
Select new partition to install. (Set to ext4 and `/`)  


Update after Linux installation finishes
```sh
# May need USB-Ethernet dongle if WiFi does not work out-of-the-box
sudo apt update
sudo apt upgrade
```

## Setup WiFi
```sh
lspci | grep -i broadcom

sudo add-apt-repository universe
sudo add-apt-repository restricted
sudo add-apt-repository multiverse
sudo apt update
sudo apt install linux-firmware linux-firmware-broadcom-wireless network-manager

sudo modprobe brcmfmac
# or fallback if brcmfmac does not work
sudo modprobe wl
```

Manage network: see if wifi is available (wlp3s0)
```sh
nmcli device status
nmcli radio wifi on

nmcli dev wifi list ifname wlp3s0
nmcli dev wifi connect "SSID_NAME" password "PASSWORD" ifname wlp3s0

nmcli dev status
ip a show wlp3s0
```

## Config ssh
Add authorized ssh keys at `~/.ssh/authorized_keys`

```sh
# Verify authorized_keys write permissions is good. (expect: strictmodes yes)
# ~               755 or 700
# ~/.ssh          700
# authorized_keys 600
# ownership        user:user everywhere
sudo sshd -T | grep strictmodes

sudo vi /etc/ssh/sshd_config
```

Set, and change port number if you like.
```
PermitRootLogin no
StrictModes yes

PasswordAuthentication no
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no

PubkeyAuthentication yes

MaxAuthTries 3
LoginGraceTime 20
ClientAliveInterval 300
ClientAliveCountMax 2
X11Forwarding no
AllowTcpForwarding no
```

Validate config before applying. (valid if no output)
```sh
sudo sshd -t

sudo systemctl reload ssh
```

Update ufw
```sh
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw enable
```

Automatic security updates
```sh
sudo apt install unattended-upgrades
sudo dpkg-reconfigure unattended-upgrades
```

## Setup laptop lid open-close behavior
Keep computer turned on even when laptop lid is closed.
```sh
sudo vi  /etc/systemd/logind.conf
```

Set:
```
HandleLidSwitch=ignore
HandleLidSwitchDocked=ignore
HandleLidSwitchExternalPower=ignore
```

Restart service
```sh
sudo systemctl restart systemd-logind
```

Turn off screen when lid is closed
```sh
sudo apt install acpid brightnessctl
```

In `/etc/acpi/events`, add files:
- lid-open-close
```
event=button/lid.*
action=/etc/acpi/events/lid-handler.sh
```

- lid-handler.sh
```
#!/bin/bash

STATE=$(cat /proc/acpi/button/lid/LID0/state)

if echo "$STATE" | grep -q "closed"; then
    brightnessctl set 0
else
    brightnessctl set 500
fi
```

Enjoy.
