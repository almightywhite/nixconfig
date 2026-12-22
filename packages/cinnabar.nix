{ appimageTools, fetchurl }:

let
  pname = "cinnabar";
  version = "0.3.6";
  src = fetchurl {
    url = "https://github.com/cinnabar-mc/cinnabar/releases/download/v${version}/Cinnabar-x86_64.AppImage";
    hash = "sha256-w/5y0JVn5t5TTmDX/PPjeasJ6Pc8O39ARssP6w2/I5g=";
  };
  appimageContents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${appimageContents}/cinnabar.desktop \
      $out/share/applications/cinnabar.desktop
    install -Dm444 ${appimageContents}/cinnabar.png \
      $out/share/pixmaps/cinnabar.png
  '';
}
