{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp executorOrigin;
  inherit (cfg.topology) services;
  inherit (cfg.topology.network) publicDomain;
  inherit (config.sops) secrets;
  networks = ["homelab-executor"];
  mapleDataDir = "/opt/homelab/maple/data";
  executorCaBundle = "/etc/executor/homelab-ca-bundle.crt";
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      homelab-executor = {
        image = "ghcr.io/usefulsoftwareco/executor-selfhost:2.0.0-beta.66@sha256:cd037b844247717c768b61ef630b7ab8928dd9fa73c26fdca5a9cfdf066325ba";
        inherit networks;
        ports = ["${bindIp}:${toString services.executor.port}:4400"];
        volumes = [
          "/opt/homelab/executor/data:/app/data"
          "/opt/homelab/ca/homelab-ca-bundle.crt:${executorCaBundle}:ro"
        ];
        environmentFiles = [secrets.homelab_executor_oidc_env.path];
        extraOptions = ["--init" "--add-host=host.docker.internal:host-gateway"];
        environment = {
          TZ = "America/New_York";
          BETTER_AUTH_URL = executorOrigin;
          SSO_DISCOVERY_URL = "https://auth.${publicDomain}/.well-known/openid-configuration";
          SSO_ALLOWED_DOMAINS = "vessia.net";
          EXECUTOR_APPS_ALLOW_PRIVATE_FETCH = "true";
          NODE_EXTRA_CA_CERTS = executorCaBundle;
          SSL_CERT_FILE = executorCaBundle;
          OTEL_EXPORTER_OTLP_TRACES_ENDPOINT = "http://host.docker.internal:14318/v1/traces";
        };
      };

      homelab-ha-mcp = {
        image = "ghcr.io/homeassistant-ai/ha-mcp:8.6.0";
        inherit networks;
        cmd = ["ha-mcp-web"];
        ports = ["${bindIp}:${toString services.haMcp.port}:8086"];
        environmentFiles = [secrets.homelab_ha_mcp_env.path];
        extraOptions = ["--network-alias=ha-mcp"];
        environment = {
          TZ = "America/New_York";
          HOMEASSISTANT_URL = "http://${cfg.homeassistant.guestIp}:${toString services.homeassistant.port}";
          MCP_HOST = "0.0.0.0";
          MCP_PORT = "8086";
          MCP_HEALTHZ = "1";
          DISABLED_TOOLS = "ha_dev_manage_server,ha_dev_manage_settings,ha_manage_security_policy,ha_write_file,ha_delete_file";
          HA_MCP_DISABLE_SETTINGS_UI = "1";
        };
      };

      homelab-maple = {
        image = "ghcr.io/mapletechlabs/maple:v0.5.0@sha256:d33b1ba036ab361aa2072bea964a869524352f3b464bce6f8324dd147a80563c";
        inherit networks;
        user = "10001:10001";
        ports = ["127.0.0.1:${toString services.maple.port}:4318"];
        cmd = ["start" "--checkpoint-interval" "4h"];
        volumes = ["${mapleDataDir}:/data"];
        environmentFiles = [secrets.homelab_maple_env.path];
        environment.MAPLE_TELEMETRY = "off";
        extraOptions = ["--network-alias=maple" "--stop-timeout=30"];
      };
    };

    systemd.services.docker-homelab-maple.unitConfig.RequiresMountsFor = mapleDataDir;
  };
}
