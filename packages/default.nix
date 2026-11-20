{ pkgs }:

let
  swindle = pkgs.callPackage ./swindle.nix { };

  dotfiles = pkgs.stdenvNoCC.mkDerivation {
    pname = "desktop-dotfiles";
    version = "1";
    src = ../home/dotfiles;
    dontBuild = true;

    installPhase = ''
      mkdir -p "$out/.config" "$out/bin"
      cp -R .config/. "$out/.config/"
      cp -R .local/bin/. "$out/bin/"
    '';
  };

  workspaceNext = pkgs.writeShellScriptBin "workspace-next" ''
    set -eu
    count="$(${swindle}/bin/smsg -T)"
    mask="$(${swindle}/bin/smsg -g -t | ${pkgs.gawk}/bin/awk '$2 == "tags" { print $4; exit }')"
    [ -n "$count" ] && [ -n "$mask" ] || exit 0
    tag=0
    while [ "$tag" -lt "$count" ] && [ $((mask & (1 << tag))) -eq 0 ]; do
      tag=$((tag + 1))
    done
    [ "$tag" -lt "$count" ] || tag=0
    ${swindle}/bin/smsg -s -t "$(( (tag + 1) % count ))"
  '';

  workspacePrevious = pkgs.writeShellScriptBin "workspace-previous" ''
    set -eu
    count="$(${swindle}/bin/smsg -T)"
    mask="$(${swindle}/bin/smsg -g -t | ${pkgs.gawk}/bin/awk '$2 == "tags" { print $4; exit }')"
    [ -n "$count" ] && [ -n "$mask" ] || exit 0
    tag=0
    while [ "$tag" -lt "$count" ] && [ $((mask & (1 << tag))) -eq 0 ]; do
      tag=$((tag + 1))
    done
    [ "$tag" -lt "$count" ] || tag=0
    ${swindle}/bin/smsg -s -t "$(( (tag + count - 1) % count ))"
  '';

  clipboard = pkgs.writeShellScriptBin "clipboard" ''
    set -eu
    selection="$(${pkgs.cliphist}/bin/cliphist list | ${pkgs.wofi}/bin/wofi --dmenu)"
    [ -n "$selection" ] || exit 0
    printf '%s\n' "$selection" | ${pkgs.cliphist}/bin/cliphist decode | ${pkgs.wl-clipboard}/bin/wl-copy
  '';

  clipboardWatch = pkgs.writeShellScriptBin "clipboard-watch" ''
    set -eu
    ${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${pkgs.cliphist}/bin/cliphist store &
    ${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${pkgs.cliphist}/bin/cliphist store &
    wait
  '';

  bluetoothWaybar = pkgs.writeShellScriptBin "bluetooth-waybar" ''
    set -eu
    icon=$'\uf293'
    if ${pkgs.bluez}/bin/bluetoothctl show 2>/dev/null | ${pkgs.gnugrep}/bin/grep -q 'Powered: yes'; then
      printf '{"text":"%s","tooltip":"Bluetooth on","class":"on"}\n' "$icon"
    else
      printf '{"text":"%s","tooltip":"Bluetooth off or unavailable","class":"off"}\n' "$icon"
    fi
  '';

  btop = pkgs.writeShellScriptBin "btop" ''
    if [ -d /run/opengl-driver/lib ]; then
      export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    fi
    exec ${pkgs.btop}/bin/btop "$@"
  '';
in
{
  inherit
    btop
    bluetoothWaybar
    clipboard
    clipboardWatch
    dotfiles
    swindle
    workspaceNext
    workspacePrevious;
}
