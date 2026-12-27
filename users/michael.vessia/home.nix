{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ../common.nix
    ../../modules/programs
    ../../modules/programs/agents
    ../../modules/programs/gcloud.nix
    ../../modules/programs/hex
    ../../modules/programs/hemoglowbin.nix
    ../../modules/programs/pup.nix
    ../../modules/secrets/flomac.nix
  ];

  home.username = "michael.vessia";
  home.homeDirectory = "/Users/michael.vessia";

  programs.ssh.includes = ["~/.namespace/ssh/*.ssh"];
  # EC2 Dev Machine; manage it with scripts/dev-machine/devm. Only flomac may
  # reach it.
  programs.ssh.settings."dev-machine" = {
    HostName = "dev-machine.bison-gray.ts.net";
    User = "michaelvessia";
  };

  # Homebrew's tap-trust checks break `brew bundle --cleanup` during darwin
  # activation for third-party taps (anomalyco): `brew trust` state
  # does not survive brew bundle runs, so activation dies before home-manager
  # ever runs. Opt out of trust checks; our taps are declared in hosts/flomac.
  # brew's launcher sources this file itself, so it applies even under the
  # activation script's stripped environment.
  home.file.".homebrew/brew.env".text = ''
    HOMEBREW_NO_REQUIRE_TAP_TRUST=1
  '';

  # Export sops-nix secrets to launchd environment (available to all GUI apps and shells)
  launchd.agents.sops-nix-env = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          /bin/wait4path /nix/store
          # Wait for actual secret file, not just directory (which may exist empty)
          /bin/wait4path "$HOME/.config/sops-nix/secrets/flocasts_npm_token"
          for secret in "$HOME/.config/sops-nix/secrets"/*; do
            # Tools read these from their files or the shell; keep them out of every app's environment.
            case "$(basename "$secret")" in trilium_etapi_token | typesafe_api_key) continue ;; esac
            name=$(basename "$secret" | tr '[:lower:]' '[:upper:]')
            value=$(cat "$secret")
            /bin/launchctl setenv "$name" "$value"
          done
        ''
      ];
      RunAtLoad = true;
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/sops-nix-env/stdout";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/sops-nix-env/stderr";
    };
  };
}
