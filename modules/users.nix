{ ... }:

{
  users.users.razz = {
    isNormalUser = true;
    description = "alex";
    extraGroups = [ "networkmanager" "wheel" "docker" ];
  };

  users.users.aga = {
    isNormalUser = true;
    description = "aga";
    extraGroups = [ "networkmanager" ];
  };

  # Preserve the current global Bash prompt.
  programs.bash = {
    interactiveShellInit = ''
      fastfetch
    '';
    promptInit = ''
      PS1='\[\e[97m\]\u@\h:\w\$\[\e[0m\] '
    '';
  };
}
