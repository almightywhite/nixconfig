{ pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };

  swindleSessionStart = pkgs.writeShellScriptBin "swindle-session" ''
    ${local.themeSwitcher}/bin/theme-switcher --restore
    exec ${local.swindle}/bin/swindle
  '';

  swindleSession = (pkgs.writeTextDir "share/wayland-sessions/swindle.desktop" ''
    [Desktop Entry]
    Version=1.0
    Name=Swindle
    Comment=The Swindle Wayland desktop
    Exec=${swindleSessionStart}/bin/swindle-session
    TryExec=${swindleSessionStart}/bin/swindle-session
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

  # Keep the system paths used by the compositor and a few existing app
  # configs, while the source of every file remains inside this repository.
  environment.etc = {
    "dotfiles".source = local.dotfiles;
    "swindle/config.lua".source = "${local.dotfiles}/.config/swindle/config.lua";
    "fastfetch/config.jsonc".source = "${local.dotfiles}/.config/fastfetch/config.jsonc";
  };
}
