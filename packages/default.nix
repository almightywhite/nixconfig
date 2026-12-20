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

  revolutionX11SessionInner = pkgs.writeShellScriptBin "revolution-x11-session-inner" ''
    set -euo pipefail

    if [ -z "''${DISPLAY:-}" ]; then
      echo "Xephyr did not provide its nested X11 display." >&2
      exit 1
    fi

    export XDG_SESSION_TYPE=x11
    unset WAYLAND_DISPLAY
    unset NIXOS_OZONE_WL

    sober_pid=
    cleanup() {
      if [ -n "$sober_pid" ]; then
        kill "$sober_pid" 2>/dev/null || true
        wait "$sober_pid" 2>/dev/null || true
      fi
    }
    trap cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM

    ${pkgs.flatpak}/bin/flatpak run --system \
      --socket=x11 --nosocket=wayland --unset-env=WAYLAND_DISPLAY \
      --env=DISPLAY="$DISPLAY" --env=XAUTHORITY="$XAUTHORITY" \
      --env=XDG_SESSION_TYPE=x11 \
      --filesystem="$XAUTHORITY:ro" \
      org.vinegarhq.Sober &
    sober_pid=$!

    sober_started=false
    for _ in $(${pkgs.coreutils}/bin/seq 1 150); do
      if ${pkgs.flatpak}/bin/flatpak ps --columns=application \
        | ${pkgs.gnugrep}/bin/grep -Fxq org.vinegarhq.Sober; then
        sober_started=true
        break
      fi
      ${pkgs.coreutils}/bin/sleep 0.2
    done

    if [ "$sober_started" != true ]; then
      echo "Sober did not start. See the app error and Xephyr log in $HOME/.local/state/revolution-x11-session." >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/sleep 3

    ${pkgs.flatpak}/bin/flatpak run --user \
      --socket=x11 --nosocket=wayland --unset-env=WAYLAND_DISPLAY \
      --env=DISPLAY="$DISPLAY" --env=XAUTHORITY="$XAUTHORITY" \
      --env=XDG_SESSION_TYPE=x11 \
      --filesystem="$XAUTHORITY:ro" \
      com.revolutionmacro.RevolutionMacro
  '';

  revolutionX11SessionServer = pkgs.writeShellScriptBin "revolution-x11-session-server" ''
    set -euo pipefail

    running_apps="$(${pkgs.flatpak}/bin/flatpak ps --columns=application)"
    for app_id in org.vinegarhq.Sober com.revolutionmacro.RevolutionMacro; do
      if printf '%s\n' "$running_apps" | ${pkgs.gnugrep}/bin/grep -Fxq "$app_id"; then
        echo "$app_id is already running. Close it, then start this session again." >&2
        exit 1
      fi
    done

    state_dir="$HOME/.local/state/revolution-x11-session"
    ${pkgs.coreutils}/bin/mkdir -p "$state_dir"
    exec > "$state_dir/session.log" 2>&1

    host_display="''${DISPLAY:-}"
    if [ -z "$host_display" ]; then
      echo "No host XWayland display is available to open the nested X11 window." >&2
      exit 1
    fi

    display_number=
    for candidate in $(${pkgs.coreutils}/bin/seq 1 99); do
      if [ ! -S "/tmp/.X11-unix/X$candidate" ] && [ ! -e "/tmp/.X$candidate-lock" ]; then
        display_number="$candidate"
        break
      fi
    done
    if [ -z "$display_number" ]; then
      echo "Could not find a free nested X11 display number." >&2
      exit 1
    fi

    nested_display=":$display_number"
    auth_file="$state_dir/Xauthority"
    ${pkgs.coreutils}/bin/rm -f "$auth_file"
    umask 077
    cookie="$(${pkgs.coreutils}/bin/od -An -N16 -tx1 /dev/urandom | ${pkgs.coreutils}/bin/tr -d ' \n')"
    ${pkgs.xauth}/bin/xauth -f "$auth_file" add "$nested_display" MIT-MAGIC-COOKIE-1 "$cookie"

    xephyr_pid=
    openbox_pid=
    inner_pid=
    cleanup() {
      set +e
      for child_pid in "$inner_pid" "$openbox_pid" "$xephyr_pid"; do
        if [ -n "$child_pid" ]; then
          kill -TERM "$child_pid" 2>/dev/null || true
        fi
      done
      for child_pid in "$inner_pid" "$openbox_pid" "$xephyr_pid"; do
        if [ -n "$child_pid" ]; then
          wait "$child_pid" 2>/dev/null || true
        fi
      done
      ${pkgs.coreutils}/bin/rm -f "$auth_file"
    }
    trap cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM

    if [ -n "''${XAUTHORITY:-}" ]; then
      DISPLAY="$host_display" XAUTHORITY="$XAUTHORITY" \
        ${pkgs.xorg-server}/bin/Xephyr "$nested_display" \
          -auth "$auth_file" -screen 1280x720 -noreset -nolisten tcp \
          > "$state_dir/xephyr.log" 2>&1 &
    else
      DISPLAY="$host_display" \
        ${pkgs.xorg-server}/bin/Xephyr "$nested_display" \
          -auth "$auth_file" -screen 1280x720 -noreset -nolisten tcp \
          > "$state_dir/xephyr.log" 2>&1 &
    fi
    xephyr_pid=$!

    export DISPLAY="$nested_display"
    export XAUTHORITY="$auth_file"
    export XDG_SESSION_TYPE=x11
    unset WAYLAND_DISPLAY
    unset NIXOS_OZONE_WL

    ready=false
    for _ in $(${pkgs.coreutils}/bin/seq 1 100); do
      if ! kill -0 "$xephyr_pid" 2>/dev/null; then
        echo "Xephyr exited while starting. See $state_dir/xephyr.log." >&2
        exit 1
      fi
      if ${pkgs.xdpyinfo}/bin/xdpyinfo -display "$nested_display" >/dev/null 2>&1; then
        ready=true
        break
      fi
      ${pkgs.coreutils}/bin/sleep 0.1
    done
    if [ "$ready" != true ]; then
      echo "Xephyr did not become ready. See $state_dir/xephyr.log." >&2
      exit 1
    fi

    ${pkgs.openbox}/bin/openbox --sm-disable > "$state_dir/openbox.log" 2>&1 &
    openbox_pid=$!
    ${pkgs.coreutils}/bin/sleep 0.2
    if ! kill -0 "$openbox_pid" 2>/dev/null; then
      echo "Openbox failed to start. See $state_dir/openbox.log." >&2
      exit 1
    fi

    ${revolutionX11SessionInner}/bin/revolution-x11-session-inner &
    inner_pid=$!
    status=0
    wait "$inner_pid" || status=$?
    exit "$status"
  '';

  revolutionX11Session = pkgs.writeShellScriptBin "revolution-x11-session" ''
    set -euo pipefail

    if ${pkgs.systemd}/bin/systemctl --user is-active --quiet revolution-x11-session.service; then
      exit 0
    fi

    ${pkgs.systemd}/bin/systemctl --user import-environment \
      DISPLAY WAYLAND_DISPLAY XDG_RUNTIME_DIR XDG_SESSION_TYPE XDG_CURRENT_DESKTOP
    if [ -n "''${XAUTHORITY:-}" ]; then
      ${pkgs.systemd}/bin/systemctl --user import-environment XAUTHORITY
    fi
    exec ${pkgs.systemd}/bin/systemctl --user start revolution-x11-session.service
  '';

  revolutionX11SessionDesktop = pkgs.writeTextDir
    "share/applications/revolution-x11-session.desktop"
    ''
      [Desktop Entry]
      Type=Application
      Name=Revolution Macro (Xephyr)
      Comment=Open Revolution Macro and Sober in a Xephyr X11 window
      Exec=${revolutionX11Session}/bin/revolution-x11-session
      Terminal=false
      Categories=Game;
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
    revolutionX11Session
    revolutionX11SessionServer
    revolutionX11SessionDesktop
    swindle
    themeSwitcher
    workspaceNext
    workspacePrevious
    wallpaper;
}
