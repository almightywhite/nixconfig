{ pkgs, ... }:

{
  services.cloudflare-warp.enable = true;
  services.printing.enable = true;

  programs.firefox.enable = true;
  programs.steam.enable = true;

  services.flatpak.enable = true;
  virtualisation.docker.enable = true;

  services.gnome.gnome-keyring.enable = true;

  # Let Dolphin discover, mount, and safely unmount removable drives.
  services.udisks2.enable = true;
  services.gvfs.enable = true;

  # Swindle is wlroots-based, so provide portals explicitly.
  xdg.portal.wlr.enable = true;
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  xdg.portal.config.common.default = [ "wlr" "gtk" ];

  # NixOS does not have a native services.flatpak.packages option. Keep the
  # small set of apps currently installed declarative through a one-shot
  # activation service.
  systemd.services.flatpak-apps = {
    description = "Install the Flatpak applications declared by this host";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flatpak-system-helper.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -eu
      ${pkgs.flatpak}/bin/flatpak remote-add --if-not-exists \
        flathub https://dl.flathub.org/repo/flathub.flatpakrepo
      ${pkgs.flatpak}/bin/flatpak install --system --noninteractive flathub \
        io.mrarm.mcpelauncher \
        org.vinegarhq.Sober
    '';
  };
}
