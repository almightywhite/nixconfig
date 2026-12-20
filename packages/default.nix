{ pkgs }:

let
  swindle = pkgs.callPackage ./swindle.nix { };
  cinnabar = pkgs.callPackage ./cinnabar.nix { };

  themeProfiles = pkgs.runCommand "desktop-theme-profiles" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    mkdir -p "$out/_support"
    ${pkgs.python3}/bin/python ${./theme-render.py} \
      --themes ${../assets/themes} \
      --dotfiles ${../home/dotfiles} \
      --out "$out"
    cp ${../home/files/.config/zed/settings.json} "$out/_support/zed-settings.json"
  '';

  themeSwitcher = pkgs.writeShellScriptBin "theme-switcher" ''
    export PATH="${pkgs.lib.makeBinPath [ pkgs.wofi pkgs.dunst pkgs.libnotify pkgs.procps ]}:$PATH"
    exec ${pkgs.python3}/bin/python ${./theme-switcher.py} \
      --profiles ${themeProfiles} "$@"
  '';

  dotfiles = pkgs.stdenvNoCC.mkDerivation {
    pname = "desktop-dotfiles";
    version = "1";
    src = ../home/dotfiles;
    dontBuild = true;

    installPhase = ''
      mkdir -p "$out/.config" "$out/bin"
      cp -R .config/. "$out/.config/"
      cp -R .local/bin/. "$out/bin/"
      cp -R ${themeProfiles}/coal/.config/. "$out/.config/"
      sed -i 's|@HOME@|/home/alex|g' "$out/.config/qt6ct/qt6ct.conf"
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

  wallpaper = pkgs.writeShellScriptBin "wallpaper" ''
    set -eu
    wallpaper_dir="/etc/nixconfig/assets/wallpapers"
    config_file="$HOME/.config/swindle/wallpaper"
    mode="''${1:-select}"

    available="$(${pkgs.findutils}/bin/find "$wallpaper_dir" -maxdepth 1 -type f \
      \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) -printf '%f\n' \
      | ${pkgs.coreutils}/bin/sort)"
    [ -n "$available" ] || exit 0

    if [ "$mode" = "current" ]; then
      selection="$(${pkgs.coreutils}/bin/cat "$config_file" 2>/dev/null || true)"
      case "$selection" in
        "Mountain") selection="mountain.jpg" ;;
        "White Reeds") selection="white_reeds.jpg" ;;
      esac
      if ! printf '%s\n' "$available" | ${pkgs.gnugrep}/bin/grep -Fxq -- "$selection"; then
        if printf '%s\n' "$available" | ${pkgs.gnugrep}/bin/grep -Fxq -- "mountain.jpg"; then
          selection="mountain.jpg"
        else
          selection="$(printf '%s\n' "$available" | ${pkgs.coreutils}/bin/head -n 1)"
        fi
      fi
    else
      selection="$(printf '%s\n' "$available" | ${pkgs.wofi}/bin/wofi --dmenu --prompt "Wallpaper")"
      [ -n "$selection" ] || exit 0
    fi

    image="$wallpaper_dir/$selection"
    [ -f "$image" ] || exit 0

    if [ "$mode" != "current" ]; then
      ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$config_file")"
      printf '%s\n' "$selection" > "$config_file"
    fi

    ${pkgs.procps}/bin/pkill -x swaybg || true
    exec ${pkgs.swaybg}/bin/swaybg -i "$image" -m fill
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
    cinnabar
    clipboard
    clipboardWatch
    dotfiles
    swindle
    themeSwitcher
    workspaceNext
    workspacePrevious
    wallpaper;
}
