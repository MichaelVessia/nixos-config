{
  config,
  lib,
  pkgs,
  ...
}: {
  services.opentelemetry-collector = {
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
    };
  };
}
