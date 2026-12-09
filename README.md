# NixOS configuration

This flake reproduces the configured NixOS desktop on an already-installed
NixOS 26.11 system. It sets up the `alex` account, Home Manager, Swindle, and
the configured desktop services.

## Apply the configuration

Clone this repository into `/etc/nixconfig`:

```sh
sudo install -d -o "$USER" -g users /etc/nixconfig
git clone https://github.com/almightywhite/nixconfig.git /etc/nixconfig
cd /etc/nixconfig
```

This configuration is managed from `/etc/nixconfig`; `nixos-rebuild` reads
the flake there directly. It does not use `/etc/nixos`.

For a different machine, regenerate its hardware configuration and review the
machine-specific settings before rebuilding:

```sh
sudo nixos-generate-config --show-hardware-config > hosts/nixos/hardware-configuration.nix
```

Review `hosts/nixos/configuration.nix` for the NVIDIA setting and games-drive
UUID. This configuration uses the `alex` account. On an existing installation,
it does not move files from `/home/razz` or transfer that account's password.

The games SSD mounts at `/mnt/games`. After rebuilding, open Steam's Storage
settings and add `/mnt/games/SteamLibrary` as a library folder if Steam still
shows the previous `/run/media/alex/games/SteamLibrary` location.

Build and activate the system:

```sh
sudo nixos-rebuild switch --flake /etc/nixconfig#nixos
```

The flake enables `nix-command` and `flakes`; if your current NixOS system does
not have flakes enabled yet, enable them in its existing NixOS configuration
and rebuild once before running the command above.

The flake lock file pins NixOS and Home Manager inputs. Update it only when
intentionally changing dependency versions.

Drop `.jpg`, `.jpeg`, or `.png` images into `assets/wallpapers`; the wallpaper
picker reads that folder directly. Press **Super+Shift+W** in Swindle to choose
one. New files appear on the next picker open without a rebuild.
