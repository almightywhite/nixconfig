{ config, lib, pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };

  # The pinned nixpkgs VS Code package expects a bundled ripgrep binary that
  # is absent from the current upstream VS Code archive. Seed the path so the
  # package's existing patch phase can replace it with Nix's ripgrep.
  vscode = pkgs.vscode.overrideAttrs (old: {
    prePatch = (old.prePatch or "") + ''
      mkdir -p resources/app/node_modules/@vscode/ripgrep/bin
      touch resources/app/node_modules/@vscode/ripgrep/bin/rg
    '';
  });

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
in
{
  home.username = "razz";
  home.homeDirectory = "/home/${config.home.username}";
  home.stateVersion = "26.05";

  home.sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];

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

  # The application-specific files stay in their native formats, but every
  # one is declared and linked by this Nix module.
  home.file = {
    ".config/btop/btop.conf" = managed ./dotfiles/.config/btop/btop.conf;
    ".config/btop/themes/pastel.theme" = managed ./dotfiles/.config/btop/themes/razz.theme;

    ".config/cava/config" = managed ./dotfiles/.config/cava/config;
    ".config/cava/shaders/bar_spectrum.frag" = managed ./dotfiles/.config/cava/shaders/bar_spectrum.frag;
    ".config/cava/shaders/eye_of_phi.frag" = managed ./dotfiles/.config/cava/shaders/eye_of_phi.frag;
    ".config/cava/shaders/northern_lights.frag" = managed ./dotfiles/.config/cava/shaders/northern_lights.frag;
    ".config/cava/shaders/pass_through.vert" = managed ./dotfiles/.config/cava/shaders/pass_through.vert;
    ".config/cava/shaders/spectrogram.frag" = managed ./dotfiles/.config/cava/shaders/spectrogram.frag;
    ".config/cava/shaders/winamp_line_style_spectrum.frag" = managed ./dotfiles/.config/cava/shaders/winamp_line_style_spectrum.frag;
    ".config/cava/themes/solarized_dark" = managed ./dotfiles/.config/cava/themes/solarized_dark;
    ".config/cava/themes/tricolor" = managed ./dotfiles/.config/cava/themes/tricolor;

    ".config/dunst/dunstrc" = managed ./dotfiles/.config/dunst/dunstrc;
    ".config/fastfetch/config.jsonc" = managed ./dotfiles/.config/fastfetch/config.jsonc;
    ".config/foot/foot.ini" = managed ./dotfiles/.config/foot/foot.ini;
    ".config/mimeapps.list" = managed ./dotfiles/.config/mimeapps.list;

    ".config/nvim/init.lua" = managed ./dotfiles/.config/nvim/init.lua;
    ".config/nvim/lua/svim/dashboard.lua" = managed ./dotfiles/.config/nvim/lua/svim/dashboard.lua;
    ".config/nvim/lua/svim/defaults.lua" = managed ./dotfiles/.config/nvim/lua/svim/defaults.lua;
    ".config/nvim/lua/svim/git.lua" = managed ./dotfiles/.config/nvim/lua/svim/git.lua;
    ".config/nvim/lua/svim/init.lua" = managed ./dotfiles/.config/nvim/lua/svim/init.lua;
    ".config/nvim/lua/svim/plugins.lua" = managed ./dotfiles/.config/nvim/lua/svim/plugins.lua;

    ".config/qt6ct/qt6ct.conf" = managed ./dotfiles/.config/qt6ct/qt6ct.conf;
    ".config/qt6ct/colors/swindle.conf" = managed ./dotfiles/.config/qt6ct/colors/swindle.conf;
    ".config/swindle/config.lua" = managed ./dotfiles/.config/swindle/config.lua;
    ".config/waybar/config.jsonc" = managed ./dotfiles/.config/waybar/config.jsonc;
    ".config/waybar/config" = managed ./dotfiles/.config/waybar/config.jsonc;
    ".config/waybar/style.css" = managed ./dotfiles/.config/waybar/style.css;
    ".config/wofi/style.css" = managed ./dotfiles/.config/wofi/style.css;

    ".local/bin/brightness" = managed ./dotfiles/.local/bin/brightness;
    ".local/bin/confetch" = managed ./dotfiles/.local/bin/confetch;
    ".local/bin/panes" = managed ./dotfiles/.local/bin/panes;
    ".local/bin/pick" = managed ./dotfiles/.local/bin/pick;
    ".local/bin/scrot" = managed ./dotfiles/.local/bin/scrot;
    ".local/bin/termipedia" = managed ./dotfiles/.local/bin/termipedia;
    ".local/bin/volume" = managed ./dotfiles/.local/bin/volume;

    # Stable user-level settings discovered outside the original dotfiles
    # directory. Browser profiles, caches, databases, and credentials are
    # intentionally not managed here.
    ".config/Code/User/settings.json" = managed ./files/.config/Code/User/settings.json;
    ".config/zed/settings.json" = managed ./files/.config/zed/settings.json;
    ".config/zed/themes/darcula-dark.json" = managed ./files/.config/zed/themes/darcula-dark.json;
    ".config/zed/themes/mini-dark.json" = managed ./files/.config/zed/themes/mini-dark.json;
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
