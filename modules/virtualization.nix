{ config, lib, pkgs, ... }:

let
  cfg = config.myVirtualization;
in
{
  options.myVirtualization = {
    libvirt.enable = lib.mkEnableOption "KVM/libvirt virtual machines";
    igpuPassthrough.enable = lib.mkEnableOption
      "Intel UHD 770 passthrough to a virtual machine";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.libvirt.enable {
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
      users.users.alex.extraGroups = [ "libvirtd" ];

      systemd.tmpfiles.rules = [
        "d /home/alex/VirtualMachines 0700 alex users -"
        "d /home/alex/VirtualMachines/debian13 0700 alex users -"
      ];
    })

    (lib.mkIf cfg.igpuPassthrough.enable {
      # This host has an Intel Core i7-12700K and Intel UHD 770 at 00:02.0
      # (8086:4680). Bind it to VFIO early so the RTX remains available to NixOS.
      boot.kernelParams = [ "intel_iommu=on" "iommu=pt" "vfio-pci.ids=8086:4680" ];
      boot.initrd.kernelModules = [ "vfio" "vfio_pci" "vfio_iommu_type1" ];
      boot.blacklistedKernelModules = [ "i915" "xe" ];
    })
  ];
}
