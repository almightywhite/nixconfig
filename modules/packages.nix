{ pkgs, ... }:

let
  local = import ../packages { inherit pkgs; };
in
{
  environment.systemPackages = with pkgs; [
    gcc
    go_1_26

    local.swindle
    local.cinnabar
    local.dotfiles
    local.wallpaper
    local.workspaceNext
    local.workspacePrevious
    local.clipboard
    local.clipboardWatch
    local.bluetoothWaybar
    local.themeSwitcher

    thunar
    imv
    pinta
    mpv
    foot
    waybar
    dunst
    wofi
    qt6Packages.qt6ct
    adwaita-icon-theme
    grim
    slurp
    wayshot
    swaybg
    bluez
    wl-clipboard
    cliphist
    brightnessctl
    wlr-randr
    imagemagick
    curl
    jq
    fzf
    less
    unzip
    zip
    unrar
    chromium
  ];
}
