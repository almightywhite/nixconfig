{ pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };

  swindleSession = (pkgs.writeTextDir "share/wayland-sessions/swindle.desktop" ''
    [Desktop Entry]
    Version=1.0
    Name=Swindle
    Comment=The Swindle Wayland desktop
    Exec=${local.swindle}/bin/swindle
    TryExec=${local.swindle}/bin/swindle
    Type=Application
    DesktopNames=Swindle
  '').overrideAttrs (_: {
    passthru.providedSessions = [ "swindle" ];
  });
in
{
  services.displayManager.gdm.enable = true;
  services.displayManager.sessionPackages = [ swindleSession ];
  services.displayManager.defaultSession = "swindle";

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    GTK_THEME = "Adwaita:dark";
    QT_QPA_PLATFORMTHEME = "qt6ct";
  };

}
