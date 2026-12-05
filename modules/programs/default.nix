{
  config,
  pkgs,
  pkgs-unstable,
  inputs,
  ...
}: {
  imports = [
    ./browsers
    ./nvf
    ./common.nix
    ./dms
    ./ghostty.nix
    ./git.nix
    ./media.nix
    ./shell.nix
    ./ssh.nix
    ./paperless-cli.nix
    ./hass-cli.nix
    ./kuma-cli.nix
    ./t3.nix
    ./karabiner.nix
  ];
}
