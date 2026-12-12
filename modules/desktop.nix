{ pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };

  swindleSessionStart = pkgs.writeShellScriptBin "swindle-session" ''
    ${local.themeSwitcher}/bin/theme-switcher --restore

    ${local.swindle}/bin/swindle &
    swindle_pid=$!
    cleanup() {
      if [ -n "$swindle_pid" ]; then
        kill "$swindle_pid" 2>/dev/null || true
        wait "$swindle_pid" 2>/dev/null || true
      fi
      systemctl --user stop swindle-session.target 2>/dev/null || true
    }
    trap cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    wait "$swindle_pid"
    status=$?
    swindle_pid=
    exit "$status"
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
  programs.dconf.enable = true;

  # Let the session launcher start this target after Swindle has set its
  # Wayland environment. It pulls in systemd's protected graphical-session
  # target as a dependency, and stops with it when the session ends.
  systemd.user.targets.swindle-session = {
    description = "Swindle compositor session";
    documentation = [ "man:systemd.special(7)" ];
    bindsTo = [ "graphical-session.target" ];
    wants = [ "graphical-session-pre.target" ];
    after = [ "graphical-session-pre.target" ];
  };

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
