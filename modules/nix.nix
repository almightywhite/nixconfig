{ ... }:

{
  nixpkgs.config = {
    allowUnfree = true;
    permittedInsecurePackages = [ "ventoy-1.1.12" "ventoy-1.1.17" ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}
