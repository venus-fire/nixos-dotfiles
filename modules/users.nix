{ pkgs, ... }:

{
  # Register Zsh as a known shell so NixOS adds it to /etc/shells
  programs.zsh.enable = true;

  users.users."venus" = {
    isNormalUser = true;
    description = "venus fire";
    extraGroups = [ "networkmanager" "wheel" "dialout" ];
    packages = [];

    # Set Zsh as the default login shell (replaces Bash)
    shell = pkgs.zsh;

    # Key-only SSH access (sshd is enabled in modules/services.nix). The private
    # half lives at ~/.ssh/id_ed25519 on venus. To grant another machine access,
    # add its public key here and rebuild — no ~/.ssh/authorized_keys editing on
    # the target, so it survives a reinstall.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKBoh5TjY9KOZb/hpgHuUcKGnosbH2zypz4V8/4iPGKn hermes@venus nixos-dotfiles"
    ];
  };
}
