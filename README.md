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

## Desktop themes

Theme profiles live in `assets/themes` as JSON documents (the `.jsonc`
extension is kept for compatibility). Each profile must define the `Main`,
`Terminal`, `syntax`, and `Zed` sections used by `coal.jsonc`. Zed's app-specific
colors live in its `Zed` section; `Main.Editor_background` controls the editor
surface separately while keeping its existing Mini Dark appearance. The Nix
build generates the matching Swindle, Wofi, Waybar, Dunst, Foot, Zed, Qt, GTK,
Fastfetch, Cava, and Neovim configs from those values. Btop uses its TTY palette
inside Foot, so it inherits Foot's generated ANSI colors. Add or edit a profile,
then rebuild the system to package it.

Press **Super+Shift+T** to open the Wofi theme picker. The selected profile is
saved in user state and restored before Swindle starts. Swindle, Waybar, Dunst,
Cava, and Zed reload their available settings; existing Foot, GTK, Qt, and
Neovim windows keep their current colors until reopened.
