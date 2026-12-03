{inputs, ...}: {
  sops = {
    defaultSopsFile = inputs.nixos-secrets + "/secrets/foundry.yaml";

    # Age key location (generated once, stored outside nix store)
    age.keyFile = "/home/michaelvessia/.config/sops/age/keys.txt";

    # Declare secrets here (must match keys in secrets/foundry.yaml)
    secrets.flocasts_npm_token = {};
    secrets.cliproxyapi_management_key = {};
    secrets.cliproxyapi_access_key.sopsFile = inputs.nixos-secrets + "/secrets/cliproxy.yaml";
  };
}
