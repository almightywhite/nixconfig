{ pkgs }:

let
  swindle = pkgs.callPackage ./swindle.nix { };

  themeRuntimeInputs = with pkgs; [
    coreutils
    dunst
    findutils
    gawk
    gnugrep
    gnused
    jq
    libnotify
    procps
    swaybg
    wofi
  ];

  themeSystem = pkgs.stdenvNoCC.mkDerivation {
    pname = "nixconfig-theme-system";
    version = "1";
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.makeWrapper ];

    installPhase = ''
      mkdir -p "$out/bin" "$out/share/nixconfig/themes" \
        "$out/share/nixconfig/templates" "$out/share/nixconfig/assets"
      cp -R ${../themes}/. "$out/share/nixconfig/themes/"
      cp -R ${../home/theme-templates}/. "$out/share/nixconfig/templates/"
      cp -R ${../assets}/. "$out/share/nixconfig/assets/"

      install -Dm755 ${../home/theme-templates/theme-apply} \
        "$out/bin/theme-apply"
      install -Dm755 ${../home/theme-templates/theme-switcher} \
        "$out/bin/theme-switcher"
      substituteInPlace "$out/bin/theme-apply" \
        --replace-fail '@THEMES_DIR@' "$out/share/nixconfig/themes" \
        --replace-fail '@TEMPLATES_DIR@' "$out/share/nixconfig/templates" \
        --replace-fail '@ASSETS_DIR@' "$out/share/nixconfig/assets"
      substituteInPlace "$out/bin/theme-switcher" \
        --replace-fail '@THEMES_DIR@' "$out/share/nixconfig/themes" \
        --replace-fail '@THEME_APPLY@' "$out/bin/theme-apply"
      wrapProgram "$out/bin/theme-apply" \
        --prefix PATH : "${pkgs.lib.makeBinPath themeRuntimeInputs}"
      wrapProgram "$out/bin/theme-switcher" \
        --prefix PATH : "${pkgs.lib.makeBinPath themeRuntimeInputs}"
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

  btopNvidia = pkgs.writeShellScriptBin "btop" ''
    export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    exec ${pkgs.btop}/bin/btop "$@"
  '';
in
{
  inherit
    btopNvidia
    bluetoothWaybar
    clipboard
    clipboardWatch
    themeSystem
    swindle
    workspaceNext
    workspacePrevious;
}
