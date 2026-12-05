{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp;
  inherit (cfg.topology) services;
  inherit (cfg.topology.network) publicDomain teddycloudMtls;
  homepagePort = toString services.homepage.port;
  teddycloudPaths = [
    "certs"
    "config"
    "data/content"
    "data/library"
    "data/www/custom_img"
    "data/firmware"
    "data/cache"
    "data/www/plugins"
  ];
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      garage-frame = lib.mkIf cfg.frame.enable {
        image = "ghcr.io/michaelvessia/garage-frame:latest@sha256:dcfc82a641dca226cc6aaf55784e41c5e81c32d9bb3e77033441c6a77bc99e3e";
        ports = ["${toString services.frame.port}:8080"];
        volumes = ["/opt/garage-frame/frame.env:/run/frame/frame.env:ro"];
        environment = {
          FRAME_ENV_FILE = "/run/frame/frame.env";
          FRAME_WEB_ROOT = "/app/web/dist";
          OTEL_EXPORTER_OTLP_ENDPOINT = "http://host.docker.internal:14318";
          OTEL_TRACES_EXPORTER = "otlp";
        };
        extraOptions = [
          "--read-only"
          "--add-host=host.docker.internal:host-gateway"
          "--stop-timeout=10"
          "--health-cmd=bun -e 'const r = await fetch(\"http://127.0.0.1:8080/health\"); if (!r.ok) process.exit(1)'"
          "--health-interval=30s"
          "--health-timeout=5s"
          "--health-start-period=10s"
          "--health-retries=3"
        ];
      };

      homelab-uptimekuma = {
        image = "louislam/uptime-kuma:2.5.5";
        ports = ["${cfg.hostIp}:${toString services.uptimekuma.port}:3001"];
        volumes = [
          "/opt/homelab/uptimekuma/data:/app/data"
          "/opt/homelab/ca/caddy-local-root.crt:/etc/uptime-kuma/caddy-local-root.crt:ro"
        ];
        environment.NODE_EXTRA_CA_CERTS = "/etc/uptime-kuma/caddy-local-root.crt";
      };

      homelab-homepage = {
        image = "ghcr.io/gethomepage/homepage:v2.2.0";
        ports = ["${bindIp}:${homepagePort}:3000"];
        volumes = [
          "/opt/homelab/homepage/config:/app/config"
          "/opt/homelab/homepage/icons:/app/public/icons:ro"
          "/opt/homelab/homepage/env:/run/homepage-env:ro"
          "/opt/homelab/ca/caddy-local-root.crt:/etc/homepage/caddy-local-root.crt:ro"
        ];
        environment = {
          HOMEPAGE_ALLOWED_HOSTS = lib.concatStringsSep "," (services.homepage.domains
            ++ [
              publicDomain
              "homepage.${publicDomain}"
              "${cfg.hostIp}:${homepagePort}"
              "127.0.0.1:${homepagePort}"
            ]);
          NODE_EXTRA_CA_CERTS = "/etc/homepage/caddy-local-root.crt";
          PUID = "0";
          PGID = "0";
        };

        # Docker's env-file parser keeps the quotes in Homepage's secret values.
        entrypoint = "/bin/sh";
        cmd = [
          "-c"
          ''
            for f in /run/homepage-env/*.env; do
              [ -r "$f" ] || continue
              while IFS= read -r line || [ -n "$line" ]; do
                case "$line" in
                  ""|'#'*) continue ;;
                  *=*)
                    key=''${line%%=*}
                    val=''${line#*=}
                    case "$val" in
                      \"*\") val=''${val#\"}; val=''${val%\"} ;;
                      \'*\') val=''${val#\'}; val=''${val%\'} ;;
                    esac
                    export "$key=$val"
                    ;;
                esac
              done < "$f"
            done
            exec docker-entrypoint.sh node server.js
          ''
        ];
      };

      homelab-teddycloud = {
        image = "ghcr.io/toniebox-reverse-engineering/teddycloud:tc_v0.7.1";
        ports = [
          "127.0.0.1:${toString services.teddycloud.port}:80"
          "${teddycloudMtls.address}:${toString teddycloudMtls.port}:443"
        ];
        volumes = map (path: "/opt/homelab/teddycloud/${path}:/teddycloud/${path}") teddycloudPaths;
        environment = {
          PUID = "1000";
          PGID = "1000";
          TEDDYCLOUD_WEB_AUTH_DISABLE = "1";
        };
      };

      homelab-music-assistant = {
        image = "ghcr.io/music-assistant/server:2.10.13";
        extraOptions = ["--network=host"];
        volumes = ["/opt/homelab/music-assistant/data:/data"];
        environment.TZ = "America/New_York";
      };
    };
  };
}
