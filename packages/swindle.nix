{ lib
, stdenv
, meson
, ninja
, pkg-config
, wayland-protocols
, wayland-scanner
, wayland
, wlroots_0_20
, pixman
, libxkbcommon
, libinput
, lua5_4
, libxcb
, libxcb-wm
}:

stdenv.mkDerivation {
  pname = "swindle";
  version = "0.1";

  src = lib.cleanSourceWith {
    src = ../sources/swindle;
    filter = path: type:
      let name = builtins.baseNameOf (toString path);
      in !builtins.elem name [ ".git" ".direnv" "build" "result" ];
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    wayland-protocols
    wayland-scanner
  ];

  buildInputs = [
    wayland
    wlroots_0_20
    pixman
    libxkbcommon
    libinput
    lua5_4
    libxcb
    libxcb-wm
  ];

  mesonFlags = [ "-Dxwayland=true" ];

  meta = {
    description = "A wlroots-based Wayland compositor with Lua configuration";
    homepage = "https://scm.hgdump.net/tsukasa/swindle";
    license = with lib.licenses; [ gpl3Only mit isc ];
    mainProgram = "swindle";
    platforms = lib.platforms.linux;
  };
}
