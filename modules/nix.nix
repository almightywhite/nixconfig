{ ... }:

{
  nixpkgs.config = {
    allowUnfree = true;
    permittedInsecurePackages = [ "ventoy-1.1.18" ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}
