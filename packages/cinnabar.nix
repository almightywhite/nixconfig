{ appimageTools, fetchurl }:

let
  pname = "cinnabar";
  version = "0.4.1";
  src = fetchurl {
    url = "https://github.com/cinnabar-mc/cinnabar/releases/download/v${version}/Cinnabar-x86_64.AppImage";
    hash = "sha256-LN9XmQPMHkkYRD4yU1wtcdhGFo6XriEW7m1XjeTfU5U=";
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
