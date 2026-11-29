{
  config,
  lib,
  ...
}: let
  cfg = config.vaults;
  localVault =
    if cfg.profile == "work"
    then "flosports"
    else "private";
in {
  options.vaults = {
    profile = lib.mkOption {
      type = lib.types.enum ["work" "personal"];
      description = "Select work or personal vaults for this device.";
    };
    capturePath = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "Default destination for notes that have not been reviewed for sharing.";
    };
  };

  config = {
    vaults.capturePath = "${config.home.homeDirectory}/vaults/${localVault}";
    home.sessionVariables.OBSIDIAN_VAULT_PATH = cfg.capturePath;

    home.activation.vaultDirectories = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run mkdir -p "$HOME/vaults/brain" ${lib.escapeShellArg cfg.capturePath}
    '';
  };
}
