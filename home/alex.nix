{ config, lib, pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };

  managed = source: {
    inherit source;
    force = true;
  };

  portableText = source: {
    force = true;
    text = lib.replaceStrings
      [ "@HOME@" ]
      [ config.home.homeDirectory ]
      (builtins.readFile source);
  };

  cleanupStaleGvfsHomeMount = pkgs.writeShellScript "cleanup-stale-gvfs-home-mount" ''
    legacy_mount="${config.home.homeDirectory}/.gvfs"
    filesystem_type="$(${pkgs.util-linux}/bin/findmnt --noheadings --raw --mountpoint "$legacy_mount" --output FSTYPE 2>/dev/null || true)"

    if [ "$filesystem_type" = "fuse.gvfsd-fuse" ] \
      && ! ${pkgs.coreutils}/bin/ls -A -- "$legacy_mount" >/dev/null 2>&1; then
      # The Nix store binary lacks the setuid permissions needed to unmount FUSE.
      /run/wrappers/bin/fusermount3 -uz "$legacy_mount"
    fi
  '';
in
{
  home.username = "alex";
  home.homeDirectory = "/home/${config.home.username}";
  home.stateVersion = "26.05";

  home.sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];

  # Advertise a dark system preference to GTK and libadwaita apps that follow
  # the desktop color-scheme setting.
  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  home.packages = with pkgs; [
    local.btop
    cava
    discord
    fastfetch
    git
    gh
    codex
    spotify
    ventoy-full
    zed-editor
    varia
    local.revolutionX11Session
    local.revolutionX11SessionDesktop
  ];

  # Swindle is a minimal Wayland session, so start a polkit agent explicitly
  # for authorization prompts from UDisks and other desktop services.
  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    Unit.Description = "Polkit authentication agent";
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
      RestartSec = 1;
    };
  };

  # GVFS normally exposes its FUSE mount under /run/user/$UID/gvfs. If a
  # previous session leaves behind a disconnected legacy ~/.gvfs mount,
  # Thunar reports a Transport endpoint error while scanning the home folder.
  # Detach only that stale GVFS mount before the graphical session is ready.
  systemd.user.services.cleanup-stale-gvfs-home-mount = {
    Unit = {
      Description = "Clean up a stale legacy GVFS mount";
      After = [ "gvfs-daemon.service" ];
      Before = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = cleanupStaleGvfsHomeMount;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.revolution-x11-session = {
    Unit = {
      Description = "Revolution Macro Xephyr X11 window";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${local.revolutionX11SessionServer}/bin/revolution-x11-session-server";
      KillMode = "control-group";
      Restart = "no";
      TimeoutStopSec = 20;
    };
  };

  # The application-specific files stay in their native formats, but every
  # static file is declared and linked by this Nix module. Theme-generated
  # configs are materialized by theme-switcher so they remain writable.
  home.file = {
    ".config/btop/btop.conf" = managed ./dotfiles/.config/btop/btop.conf;

    ".config/cava/shaders/bar_spectrum.frag" = managed ./dotfiles/.config/cava/shaders/bar_spectrum.frag;
    ".config/cava/shaders/eye_of_phi.frag" = managed ./dotfiles/.config/cava/shaders/eye_of_phi.frag;
    ".config/cava/shaders/northern_lights.frag" = managed ./dotfiles/.config/cava/shaders/northern_lights.frag;
    ".config/cava/shaders/pass_through.vert" = managed ./dotfiles/.config/cava/shaders/pass_through.vert;
    ".config/cava/shaders/spectrogram.frag" = managed ./dotfiles/.config/cava/shaders/spectrogram.frag;
    ".config/cava/shaders/winamp_line_style_spectrum.frag" = managed ./dotfiles/.config/cava/shaders/winamp_line_style_spectrum.frag;
    ".config/mimeapps.list" = managed ./dotfiles/.config/mimeapps.list;

    ".config/nvim/init.lua" = managed ./dotfiles/.config/nvim/init.lua;
    ".config/nvim/lua/svim/dashboard.lua" = managed ./dotfiles/.config/nvim/lua/svim/dashboard.lua;
    ".config/nvim/lua/svim/defaults.lua" = managed ./dotfiles/.config/nvim/lua/svim/defaults.lua;
    ".config/nvim/lua/svim/git.lua" = managed ./dotfiles/.config/nvim/lua/svim/git.lua;
    ".config/nvim/lua/svim/init.lua" = managed ./dotfiles/.config/nvim/lua/svim/init.lua;
    ".config/nvim/lua/svim/plugins.lua" = managed ./dotfiles/.config/nvim/lua/svim/plugins.lua;

    ".config/waybar/config.jsonc" = managed ./dotfiles/.config/waybar/config.jsonc;

    ".local/bin/brightness" = managed ./dotfiles/.local/bin/brightness;
    ".local/bin/confetch" = managed ./dotfiles/.local/bin/confetch;
    ".local/bin/panes" = managed ./dotfiles/.local/bin/panes;
    ".local/bin/pick" = managed ./dotfiles/.local/bin/pick;
    ".local/bin/revolution-x11-session" = managed "${local.revolutionX11Session}/bin/revolution-x11-session";
    ".local/bin/scrot" = managed ./dotfiles/.local/bin/scrot;
    ".local/bin/termipedia" = managed ./dotfiles/.local/bin/termipedia;
    ".local/bin/volume" = managed ./dotfiles/.local/bin/volume;

    # Stable user-level settings discovered outside the original dotfiles
    # directory. Browser profiles, caches, databases, and credentials are
    # intentionally not managed here.
    ".local/share/zed/extensions/installed/material-icon-theme" = managed ./files/.local/share/zed/extensions/installed/material-icon-theme;
    ".config/gh/config.yml" = managed ./files/.config/gh/config.yml;
    ".config/gtk-3.0/bookmarks" = portableText ./files/.config/gtk-3.0/bookmarks;
    ".config/user-dirs.dirs" = managed ./files/.config/user-dirs/user-dirs.dirs;
    ".config/user-dirs.locale" = managed ./files/.config/user-dirs/user-dirs.locale;
    ".config/QtProject.conf" = portableText ./files/.config/QtProject.conf;
    ".config/baloofileinformationrc" = managed ./files/.config/baloofileinformationrc;
    ".config/filetypesrc" = managed ./files/.config/filetypesrc;
    ".config/pavucontrol.ini" = managed ./files/.config/pavucontrol.ini;
    ".local/share/applications/pinta.desktop" = managed ./files/.local/share/applications/pinta.desktop;
    ".local/share/applications/revolution-x11-session.desktop" = managed "${local.revolutionX11SessionDesktop}/share/applications/revolution-x11-session.desktop";

    # Keep the GitHub CLI credential helper portable. The old generated file
    # embedded an absolute store path from this machine.
    ".gitconfig" = {
      force = true;
      text = ''
      [credential "https://github.com"]
        helper =
        helper = !gh auth git-credential
      [credential "https://gist.github.com"]
        helper =
        helper = !gh auth git-credential
      '';
    };
  };

  programs.home-manager.enable = true;
}
