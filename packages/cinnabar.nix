{ appimageTools, fetchurl }:

let
  pname = "cinnabar";
  version = "0.3.5";
in
appimageTools.wrapType2 {
  inherit pname version;

  src = fetchurl {
    url = "https://github.com/cinnabar-mc/cinnabar/releases/download/v${version}/Cinnabar-x86_64.AppImage";
    hash = "sha256-NUABNqqcgZxJqkLJl3+O8LQAmUeW+5Qnr9U1qDlDvW0=";
  };
}
