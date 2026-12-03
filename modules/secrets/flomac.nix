{
  config,
  inputs,
  lib,
  ...
}: {
  sops = {
    defaultSopsFile = inputs.nixos-secrets + "/secrets/flomac.yaml";

    # Age key location on macOS
    age.keyFile = "/Users/michael.vessia/.config/sops/age/keys.txt";

    # Fix: launchd agent needs PATH for getconf and newfs_hfs (override empty default)
    environment.PATH = lib.mkForce "/usr/bin:/bin:/usr/sbin:/sbin";

    secrets.flocasts_npm_token = {};
    secrets.github_token = {};
    secrets.jira_api_token = {};
    secrets.dd_app_key = {};
    secrets.dd_api_key = {};
    secrets.dd_telemetry_api_key = {};
    secrets.rootly_api_key = {};
    secrets.cliproxyapi_access_key.sopsFile = inputs.nixos-secrets + "/secrets/cliproxy.yaml";
    # Trilium ETAPI token for agents. It has full access to the personal notes, so
    # sops-nix-env does not export it; read the file when calling Trilium.
    secrets.trilium_etapi_token = {};
  };

  home.activation.sopsNixLogDirectory = lib.hm.dag.entryBefore ["sops-nix"] ''
    mkdir -p "$HOME/Library/Logs/SopsNix"
  '';
}
