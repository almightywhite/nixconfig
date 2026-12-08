{ ... }:

{
  users.users.alex = {
    isNormalUser = true;
    description = "Alex";
    extraGroups = [ "networkmanager" "wheel" "docker" ];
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
