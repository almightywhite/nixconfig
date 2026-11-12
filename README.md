# NixOS configuration

This is the complete declarative configuration for the current `nixos` host:
system modules, the Home Manager user configuration, the Swindle source tree,
desktop dotfiles, helper scripts, wallpaper, and the currently installed
Flatpak applications.

The layout is intentionally split into host-specific files, reusable modules,
packages, and user configuration:

```text
.
├── flake.nix
├── hosts/nixos/
│   ├── configuration.nix
│   └── hardware-configuration.nix
├── modules/
├── packages/
├── home/
│   ├── razz.nix
│   ├── dotfiles/
│   └── files/
├── sources/swindle/
└── assets/mountainwp.jpg
```

## Apply it

From this directory:

```sh
sudo nixos-rebuild switch --flake .#nixos
```

The old `/etc/nixos` files can remain as a rollback reference until the new
generation has been tested. Once satisfied, make this tree the canonical
location for future rebuilds.

## Move it to another machine

1. Copy this directory to `/etc/nixconfig`.
2. Regenerate `hosts/nixos/hardware-configuration.nix` for the new disks and
   hardware:

   ```sh
   sudo nixos-generate-config --show-hardware-config \
     > /etc/nixconfig/hosts/nixos/hardware-configuration.nix
   ```

3. Adjust the hostname, username, GPU module, and disk layout if they differ.
4. Run the rebuild command above.
5. Set passwords separately; passwords are intentionally not stored here.

The current Flatpak applications are installed by the declarative
`flatpak-apps.service` after networking is available. Cloudflare WARP will
still need its account/team enrollment on a fresh machine.

## What is deliberately not copied

Browser profiles, application caches, databases, active locks, SSH/GPG keys,
keyrings, GitHub authentication tokens, Thunderbird mail data, Steam data,
and other runtime state remain outside the configuration. They are not useful
as portable Nix configuration and some contain credentials or personal data.
