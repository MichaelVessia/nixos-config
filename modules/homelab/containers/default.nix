{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.topology.network) publicDomain;
in {
  imports = [
    ./networks.nix
    ./standalone.nix
    ./auth.nix
    ./executor.nix
    ./media.nix
    ./content.nix
    ./immich.nix
    ./paperless.nix
  ];

  options.homelab.containers = {
    enable = lib.mkEnableOption "NixOS-managed homelab Docker containers";

    mediaPuid = lib.mkOption {
      type = lib.types.str;
      default = "100000";
      description = "User ID for the media containers.";
    };

    mediaPgid = lib.mkOption {
      type = lib.types.str;
      default = "100000";
      description = "Group ID for the media containers.";
    };

    bindIp = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address for container ports that Caddy proxies.";
    };

    enableDri = lib.mkOption {
      type = lib.types.bool;
      default = cfg.gpu != "none";
      defaultText = lib.literalExpression ''config.homelab.gpu != "none"'';
      description = "Give Jellyfin access to /dev/dri.";
    };

    executorOrigin = lib.mkOption {
      type = lib.types.str;
      default = "https://executor.${publicDomain}";
      defaultText = lib.literalExpression ''"https://executor.${config.homelab.topology.network.publicDomain}"'';
      description = "Public origin for Executor authentication.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.backend = "docker";
  };
}
