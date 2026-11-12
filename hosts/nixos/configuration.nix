{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/boot.nix
    ../../modules/desktop.nix
    ../../modules/hardware.nix
    ../../modules/networking.nix
    ../../modules/nix.nix
    ../../modules/packages.nix
    ../../modules/services.nix
    ../../modules/users.nix
  ];

  networking.hostName = "nixos";

  # This is the NixOS data format version, not the release being used.
  # Keep it unchanged after installing this configuration.
  system.stateVersion = "26.05";
}
