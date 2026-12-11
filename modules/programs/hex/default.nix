{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  defaultMode = lib.importJSON ./default-mode.json;
  modes = lib.importJSON ./modes.json;
  macHex = "/Applications/Hex.app/Contents/MacOS/hex";
in {
  imports = [inputs.hex.homeManagerModules.hex];

  config = lib.mkMerge [
    {
      # Hex rejects symlinks that point outside its configuration directory.
      home.activation.hexConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
        run ${pkgs.coreutils}/bin/install -D -m 0644 \
          ${./hex.config.ts} \
          ${lib.escapeShellArg "${config.xdg.configHome}/hex/hex.config.ts"}
        run ${pkgs.coreutils}/bin/install -D -m 0644 \
          ${./transformations.ts} \
          ${lib.escapeShellArg "${config.xdg.configHome}/hex/transformations.ts"}
      '';
    }

    # flomac installs Hex from the Homebrew cask.
    (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      # Use Hex's live API; never overwrite settings.json while Hex runs.
      home.activation.hexMacSettings = lib.hm.dag.entryAfter ["hexConfig"] ''
        if [ -x ${macHex} ] && ${macHex} status --json >/dev/null 2>&1; then
          run ${macHex} settings set labs.filler_words true
          run ${macHex} settings set dictation_processing.default_mode \
            ${lib.escapeShellArg (builtins.toJSON defaultMode)}
          run ${macHex} settings set dictation_processing.modes \
            ${lib.escapeShellArg (builtins.toJSON modes)}
        fi
      '';
    })

    (lib.mkIf pkgs.stdenv.hostPlatform.isLinux (let
      hexPackage = inputs.hex.packages.${pkgs.stdenv.hostPlatform.system}.hex;
      # Hex advertises IconName="anomaly.hex-symbolic" on D-Bus StatusNotifierItem,
      # but the package only ships anomaly.hex.png.
      hexTrayIcons = pkgs.runCommand "hex-tray-icons" {} ''
        for src in ${hexPackage}/share/icons/hicolor/*/apps/anomaly.hex.png; do
          size="$(basename "$(dirname "$(dirname "$src")")")"
          mkdir -p "$out/share/icons/hicolor/$size/apps"
          ln -s "$src" "$out/share/icons/hicolor/$size/apps/anomaly.hex-symbolic.png"
        done
      '';
    in {
      home.packages = [hexTrayIcons];

      programs.hex = {
        enable = true;
        package = hexPackage;
        autostart = true;
        settings = {
          "dictation_processing.default_mode" = defaultMode;
          "dictation_processing.modes" = modes;
          "labs.filler_words" = true;
          "labs.unload_idle" = true;
        };
      };
    }))
  ];
}
