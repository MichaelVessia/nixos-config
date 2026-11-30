{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.homelab;
  runnerCfg = cfg.githubRunner;
in {
  options.homelab.githubRunner = {
    enable = lib.mkEnableOption "self-hosted GitHub Actions runner for homelab-apps";

    name = lib.mkOption {
      type = lib.types.str;
      default = "hearth";
      description = "Runner name and custom label registered in GitHub Actions.";
    };
  };

  config = lib.mkIf (cfg.enable && runnerCfg.enable) {
    sops.secrets.homelab_github_runner_token = {
      sopsFile = cfg.backups.sopsFile;
      owner = "root";
      mode = "0400";
    };

    services.github-runners.homelab-apps = {
      enable = true;
      url = "https://github.com/MichaelVessia/homelab-apps";
      name = runnerCfg.name;
      replace = true;
      extraLabels = [runnerCfg.name];
      tokenFile = config.sops.secrets.homelab_github_runner_token.path;
      extraPackages = [pkgs.socat];
      serviceOverrides = {
        PrivateUsers = false;
        SupplementaryGroups = ["homelab-deploy-trigger"];
        InaccessiblePaths = ["-/run/docker.sock"];
      };
    };

    users.groups.homelab-deploy-trigger = {};
    sops.secrets.homelab_deploy_age_identity.sopsFile = cfg.backups.sopsFile;

    systemd.sockets.homelab-deploy = {
      wantedBy = ["sockets.target"];
      socketConfig = {
        ListenStream = "/run/homelab-deploy.sock";
        SocketMode = "0660";
        SocketGroup = "homelab-deploy-trigger";
        Accept = true;
        MaxConnections = 2;
      };
    };

    systemd.services."homelab-deploy@" = {
      after = ["docker.service"];
      requires = ["docker.service"];
      serviceConfig = {
        ExecStart = lib.getExe (pkgs.writeShellApplication {
          name = "deploy-homelab-release";
          runtimeInputs = with pkgs; [age bun coreutils docker gh git gnutar gzip jq nodejs unzip util-linux];
          text = builtins.readFile ./deploy-release.sh;
        });
        StandardInput = "socket";
        StandardOutput = "socket";
        StandardError = "journal";
        DynamicUser = true;
        User = "homelab-deploy";
        SupplementaryGroups = ["docker"];
        StateDirectory = "homelab-deploy";
        StateDirectoryMode = "0700";
        PrivateTmp = true;
        ProtectHome = true;
        RuntimeMaxSec = "18min";
        UMask = "0022";
        LoadCredential = "identity:${config.sops.secrets.homelab_deploy_age_identity.path}";
      };
    };
  };
}
