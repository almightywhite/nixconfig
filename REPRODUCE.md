# Reproduce this NixOS installation

These instructions rebuild the environment described by this repository on a
fresh **x86_64 UEFI** NixOS installation.

The configuration is pinned by `flake.lock` to NixOS **26.11 “Zokor”** and
Home Manager `release-26.11`. The repository currently targets:

- host name: `nixos`
- user name: `alex`
- home directory: `/home/alex`
- NVIDIA GPU support enabled, currently for an RTX 4060 Ti
- systemd-boot, GDM, and the Swindle Wayland session
- NetworkManager, PipeWire, Bluetooth, Docker, Steam, printing, Flatpak, and Cloudflare WARP
- `/` on ext4, `/boot` on a vfat EFI System Partition, and swap
- Europe/Dublin timezone and UK keyboard layout

The `system.stateVersion` and Home Manager `home.stateVersion` remain
`26.05` on purpose. They preserve the behavior of the existing installation;
they are not the release selector. Do not change them just because the flake
uses NixOS 26.11.

## Before starting

Back up every file you care about. The partitioning commands below erase the
selected disk. Confirm the disk name and size before running them.

You need:

1. A second computer or phone for downloading the installer if necessary.
2. A USB drive of at least 4 GiB.
3. A wired or Wi-Fi network connection during installation.
4. The repository URL: <https://github.com/almightywhite/nixconfig>

If the latest configuration changes are still only in your local working tree,
commit and push them first, or copy the working tree to the new machine. A
fresh `git clone` can only retrieve commits that have already been pushed.

The installer should be booted in **UEFI** mode. Secure Boot should be
disabled for this configuration unless you add a separate Secure Boot setup.

## 1. Create and boot a NixOS 26.11 installer

Download the NixOS 26.11 graphical or minimal ISO from
<https://nixos.org/download/> and write it to the USB using a tool such as
Rufus, Etcher, or `dd`. Boot the target machine from that USB in UEFI mode.

At the installer shell, become root and connect to the network:

```sh
sudo -i
nmtui
```

Choose the Wi-Fi network in `nmtui`, or use Ethernet and confirm that the
network works:

```sh
ping -c 3 github.com
```

If the keyboard is not using the UK layout while in the installer, run:

```sh
loadkeys uk
```

## 2. Identify the target disk

List disks and partitions:

```sh
lsblk -o NAME,SIZE,TYPE,FSTYPE,UUID,MOUNTPOINTS,MODEL
```

Set these variables to the disk you intend to erase. The example is for an
NVMe disk; use the actual paths shown by `lsblk`.

```sh
export DISK=/dev/nvme0n1
export ESP=/dev/nvme0n1p1
export ROOT=/dev/nvme0n1p2
export SWAP=/dev/nvme0n1p3

printf 'DISK=%s\nESP=%s\nROOT=%s\nSWAP=%s\n' "$DISK" "$ESP" "$ROOT" "$SWAP"
lsblk "$DISK"
```

Stop here if the printed disk is not the disk you want to erase.

## 3. Partition and format the disk

This creates a GPT disk with a 1 GiB EFI partition, an ext4 root partition,
and a swap partition using the final 5% of the disk. It intentionally does
not create a separate `/home`; the current configuration keeps `/home` on
`/`.

```sh
umount -R /mnt 2>/dev/null || true
swapoff "$SWAP" 2>/dev/null || true

parted --script "$DISK" mklabel gpt
parted --script "$DISK" mkpart ESP fat32 1MiB 1GiB
parted --script "$DISK" set 1 esp on
parted --script "$DISK" mkpart primary ext4 1GiB 95%
parted --script "$DISK" mkpart primary linux-swap 95% 100%

partprobe "$DISK"
mkfs.fat -F 32 -n BOOT "$ESP"
mkfs.ext4 -L nixos "$ROOT"
mkswap -L swap "$SWAP"
```

Check the result before mounting:

```sh
lsblk -f "$DISK"
```

Mount the filesystems and enable swap:

```sh
mount "$ROOT" /mnt
mkdir -p /mnt/boot
mount "$ESP" /mnt/boot
swapon "$SWAP"
```

## 4. Copy the configuration into the new system

Clone the public repository into the target filesystem:

```sh
mkdir -p /mnt/etc
git clone https://github.com/almightywhite/nixconfig.git /mnt/etc/nixconfig
cd /mnt/etc/nixconfig
```

If `git` is not present in the installer environment, run the clone through a
temporary Nix shell:

```sh
nix-shell -p git --run 'git clone https://github.com/almightywhite/nixconfig.git /mnt/etc/nixconfig'
cd /mnt/etc/nixconfig
```

## 5. Generate hardware configuration for this machine

Never reuse the checked-in hardware file for a different disk layout. Replace
it with a scan of the filesystems mounted at `/mnt`:

```sh
nixos-generate-config --root /mnt --show-hardware-config \
  > /mnt/etc/nixconfig/hosts/nixos/hardware-configuration.nix
```

Review the generated file. It must contain `/`, `/boot`, and the swap device:

```sh
sed -n '1,240p' /mnt/etc/nixconfig/hosts/nixos/hardware-configuration.nix
```

The generated file is host-specific and should be committed separately if
this is a new machine whose hardware configuration you want to keep.

## 6. Check host-specific settings

Open the host configuration:

```sh
nano /mnt/etc/nixconfig/hosts/nixos/configuration.nix
```

For the same desktop hardware, leave these values as they are:

```nix
networking.hostName = "nixos";
myHardware.nvidia.enable = true;
system.stateVersion = "26.05";
```

If this machine does not have an NVIDIA GPU, change
`myHardware.nvidia.enable` to `false`. If the username or home directory is
different, update both `flake.nix` and `home/alex.nix` consistently; this
guide assumes the existing `alex` account.

On an already-installed system, this changes the configured account to
`alex` and its home directory to `/home/alex`. NixOS does not automatically
move data from `/home/razz` or transfer the old account password. Migrate any
needed files and set a password for `alex` before removing the old account.

## 7. Build and install the system

Build the locked flake into the mounted target and install systemd-boot:

```sh
nixos-install --root /mnt --flake '/mnt/etc/nixconfig#nixos'
```

The installer asks for the root password. Use a strong password and keep it
available for recovery. The flake does not contain any password.

Set the `alex` password before rebooting:

```sh
nixos-enter --root /mnt -c 'passwd alex'
```

The repository was cloned by root, so make it editable by the new user after
the first boot. This can be done now or in the next section:

```sh
nixos-enter --root /mnt -c 'chown -R alex:users /etc/nixconfig'
```

Finish the installation:

```sh
sync
swapoff "$SWAP"
umount -R /mnt
reboot
```

Remove the USB when the machine restarts. Select the new NixOS systemd-boot
entry if the firmware does not select it automatically.

## 8. First login and activation check

At GDM, log in as `alex`. The configured default session is **Swindle**. If
GDM offers multiple sessions, select Swindle from the session menu before
logging in.

Open a terminal and run:

```sh
sudo chown -R alex:users /etc/nixconfig
cd /etc/nixconfig
nix flake check .
sudo nixos-rebuild dry-build --flake .#nixos
sudo nixos-rebuild switch --flake .#nixos
```

Check for failed services and confirm the important hardware services:

```sh
systemctl --failed
systemctl --no-pager status display-manager.service
systemctl --no-pager status pipewire.service
systemctl --no-pager status flatpak-apps.service
nvidia-smi
bluetoothctl show
wpctl status
```

The first build on a new machine may download several gigabytes. Most later
rebuilds use the binary cache and are much faster.

## 9. Complete the machine-local setup

These steps are deliberately not stored in the repository.

### Git and GitHub CLI

Set the Git identity you want on this machine and authenticate GitHub:

```sh
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
gh auth login
```

The repository installs the GitHub credential helper, but it does not contain
an account name, email address, or token.

### Cloudflare WARP

The NixOS module enables the WARP service, but registration is account- and
team-specific. For consumer WARP, the usual first setup is:

```sh
warp-cli registration new
warp-cli connect
warp-cli status
```

For an organization-managed Cloudflare One setup, use the organization’s
enrollment flow and team name instead. Do not copy WARP state from another
machine.

### Flatpak applications

After networking is online, `flatpak-apps.service` adds Flathub and installs:

- `io.mrarm.mcpelauncher`
- `org.vinegarhq.Sober`

Check them with:

```sh
flatpak remotes --system
flatpak list --system
```

If the first boot happened before networking was ready, retry the service:

```sh
sudo systemctl restart flatpak-apps.service
systemctl --no-pager status flatpak-apps.service
```

### Applications and accounts

Sign in separately to Steam, Discord, Spotify, Chromium, and any other
application that asks for an account. Their profiles, caches, databases, and
keyrings are intentionally not part of this repository.

## What this reproduces

The flake and lock file reproduce the declared packages, NixOS modules, Home
Manager files, Swindle source, desktop configuration, wallpaper, fonts,
services, systemd-boot configuration, and the two declared Flatpak IDs.

The following are intentionally not copied:

- passwords, SSH/GPG keys, keyrings, and authentication tokens
- GitHub account state in `~/.config/gh/hosts.yml`
- browser profiles and application databases/caches
- Steam game data and other large user data
- Cloudflare WARP registration and team enrollment
- Flatpak application data
- the generated hardware file for another machine

This means the declared operating-system environment is reproducible, while
private account state still has to be enrolled on the new machine.

## Normal maintenance

After changing a Nix file or pulling a repository update:

```sh
cd /etc/nixconfig
nix flake check .
sudo nixos-rebuild dry-build --flake .#nixos
sudo nixos-rebuild switch --flake .#nixos
```

The lock file is part of the reproducibility boundary. Do not run `nix flake
update` unless you intend to update dependencies and then test the result.
When intentionally updating the two stable inputs:

```sh
nix flake lock --update-input nixpkgs --update-input home-manager
nix flake check .
sudo nixos-rebuild dry-build --flake .#nixos
```

To roll back the active system generation:

```sh
sudo nixos-rebuild switch --rollback
```

You can also select an older generation from the systemd-boot menu at startup.

## Known Zokor compatibility detail

NixOS 26.11 updates Ventoy to `1.1.18`, which Nixpkgs marks insecure because
the package contains upstream binary components. This configuration uses
`ventoy-full`, so `modules/nix.nix` explicitly permits exactly
`ventoy-1.1.18`. If Ventoy is removed from `home/alex.nix`, remove that
permission too.
