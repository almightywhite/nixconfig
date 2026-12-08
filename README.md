# NixOS configuration

Reproducible NixOS 26.11 desktop configuration for the `nixos` host.

For a fresh install, follow [REPRODUCE.md](REPRODUCE.md). To rebuild an
existing installation:

```sh
sudo nixos-rebuild switch --flake /etc/nixconfig#nixos
```
