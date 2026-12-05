{
  config,
  lib,
  pkgs,
  ...
}: {
  options.hostMetrics.journald.enable =
    lib.mkEnableOption "shipping system journal logs to Maple"
    // {default = true;};

  config.services.opentelemetry-collector = {
    enable = true;
    # nixpkgs 26.11 defaults to Go 1.27, which breaks cockroachdb/swiss in otelcol-contrib 0.155.0.
    package =
      (pkgs.opentelemetry-collector-releases.override {
        buildGoModule = pkgs.buildGo126Module;
      }).otelcol-contrib;
    validateConfigFile = true;
    settings = import ./host-metrics-settings.nix {
      inherit lib;
      hostName = config.networking.hostName;
      journalctlPath =
        if config.hostMetrics.journald.enable
        then "${pkgs.systemd}/bin/journalctl"
        else null;
    };
  };
}
