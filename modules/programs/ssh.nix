{
  lib,
  config,
  pkgs,
  ...
}: let
  algorithms = import ../ssh-algorithms.nix;
in {
  # SSH configuration
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    # Host-specific configurations
    settings = {
      "*" = {
        # Fail stalled sessions after about 90 seconds instead of hanging.
        ServerAliveInterval = 30;
        ServerAliveCountMax = 3;
        AddKeysToAgent = "yes";
      };
      "managed-nixos" = {
        header = "Host arcade dev-machine forge foundry framework13 hearth sentinel";
        IdentityFile = "~/.ssh/id_mldsa44_ed25519";
        HostKeyAlgorithms = algorithms.signature;
        PubkeyAcceptedAlgorithms = algorithms.signature;
        KexAlgorithms = lib.concatStringsSep "," algorithms.keyExchange;
      };
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_rsa_legacy";
      };
      "arcade" = {
        HostName = "arcade";
        User = "michaelvessia";
      };
      "foundry" =
        {
          HostName =
            if pkgs.stdenv.hostPlatform.isDarwin
            then "foundry.bison-gray.ts.net"
            else "foundry";
          User = "michaelvessia";
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          HostKeyAlias = "192.168.1.18";
        };
      "flomac" = {
        HostName = "c6dwvf3hjg.bison-gray.ts.net";
        User = "michael.vessia";
        IdentityFile = "~/.ssh/id_rsa_legacy";
      };
      "forge" = {
        HostName = "forge";
        User = "michaelvessia";
      };
      "hearth" = {
        HostName = "192.168.1.200";
        User = "root";
      };
      "sentinel" = {
        HostName = "192.168.1.37";
        User = "pi";
      };
      "nas" = {
        HostName = "192.168.1.176";
        User = "michaelvessia";
        Port = 8222;
        IdentityFile = "~/.ssh/id_rsa_legacy";
      };
      "homeassistant" = {
        HostName = "192.168.1.227";
        User = "hassio";
        IdentityFile = "~/.ssh/id_rsa_legacy";
      };
      "udm" = {
        HostName = "192.168.1.1";
        User = "root";
        IdentityFile = "~/.ssh/id_rsa_legacy";
      };
    };
  };

  # The Nix store owner is unmapped in T3 user namespaces.
  home.file.".ssh/config".enable = false;
  home.activation.installSshConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    if [[ ! -v DRY_RUN ]]; then
      (
        sshDir="$HOME/.ssh"
        mkdir -p "$sshDir"
        chmod 0700 "$sshDir"

        tmp="$(mktemp "$sshDir/.config.XXXXXX")"
        trap 'rm -f "$tmp"' EXIT
        cat ${config.home.file.".ssh/config".source} > "$tmp"
        chmod 0600 "$tmp"
        mv -fT "$tmp" "$sshDir/config"
      )
    fi
  '';

  # Enable SSH agent service (Linux only)
  services.ssh-agent.enable = lib.mkDefault pkgs.stdenv.hostPlatform.isLinux;
}
