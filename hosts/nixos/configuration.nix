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
    ../../modules/virtualization.nix
  ];

  networking.hostName = "nixos";

  # Mount the games SSD at a stable system mount point for Steam.
  fileSystems."/mnt/games" = {
    device = "/dev/disk/by-uuid/8f7564fa-cde1-4901-9826-f5c7e06a10c9";
    fsType = "ext4";
    options = [ "nofail" ];
  };

  systemd.tmpfiles.rules = [
    "d /mnt 0755 root root -"
    "d /mnt/games 0755 root root -"
  ];

  # This host has an NVIDIA RTX 4060 Ti. Leave this false or remove it on
  # hosts without NVIDIA hardware.
  myHardware.nvidia.enable = true;

  myVirtualization.libvirt.enable = true;
  myVirtualization.igpuPassthrough.enable = false;

  # This is the NixOS data format version, not the release being used.
  # Keep it unchanged after installing this configuration.
  system.stateVersion = "26.05";
}
