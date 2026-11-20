{ config, lib, pkgs, ... }:

{
  options.myHardware.nvidia.enable = lib.mkEnableOption "NVIDIA GPU support";

  config = {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    services.xserver.videoDrivers = lib.mkIf config.myHardware.nvidia.enable [ "nvidia" ];

    hardware.nvidia = lib.mkIf config.myHardware.nvidia.enable {
      modesetting.enable = true;
      powerManagement.enable = false;
      open = false;
      nvidiaSettings = true;
      package = config.boot.kernelPackages.nvidiaPackages.stable;
    };

    services.pulseaudio.enable = false;
    security.rtkit.enable = true;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      extraConfig.pipewire."92-clock-rates" = {
        "context.properties" = {
          "default.clock.rate" = 48000;
          "default.clock.allowed-rates" = [ 44100 48000 ];
        };
      };
    };

    hardware.bluetooth = {
      enable = true;
      powerOnBoot = true;
    };

    fonts.packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      nerd-fonts.iosevka-term-slab
    ];
  };
}
