# NixOS configuration

This repository contains the declarative NixOS, Home Manager, Swindle, desktop
dotfiles, helper scripts, wallpaper, and Flatpak declarations for the `nixos`
host. It is pinned to NixOS 26.11 “Zokor” in `flake.lock`.

For the complete fresh-install procedure, read
[REPRODUCE.md](REPRODUCE.md). It covers disk preparation, hardware scanning,
installation, passwords, first boot, account enrollment, verification,
rollback, and the machine-local state that is intentionally excluded.

For an already-installed machine, run:

```sh
sudo nixos-rebuild switch --flake .#nixos
```

The repository is intended to be public. Credentials, Git identity,
application state, and other private runtime data remain outside the tree.
