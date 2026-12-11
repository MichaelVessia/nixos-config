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
    secrets.cliproxyapi_access_key.sopsFile = inputs.nixos-secrets + "/secrets/cliproxy.yaml";
    # Trilium ETAPI token for agents. It has full access to the personal notes, so
    # sops-nix-env does not export it; read the file when calling Trilium.
    secrets.trilium_etapi_token = {};
    # TypeSafe Jev key for the anti-slop Jev lint rules. sops-nix-env does not
    # export it, so GUI editors do not send a paid request on each edit. The
    # interactive shell exports it for git hooks.
    secrets.typesafe_api_key.sopsFile = inputs.nixos-secrets + "/secrets/typesafe.yaml";
  };

  home.activation.sopsNixLogDirectory = lib.hm.dag.entryBefore ["sops-nix"] ''
    mkdir -p "$HOME/Library/Logs/SopsNix"
  '';
}
