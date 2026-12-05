{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp;
  inherit (cfg.topology) services;
  inherit (cfg.topology.nas.mounts) media;
  freshrssNetworks = ["homelab-freshrss"];
  tubearchivistNetworks = ["homelab-tubearchivist"];
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      homelab-freshrss-db = {
        image = "postgres:16.15-alpine";
        networks = freshrssNetworks;
        volumes = [
          "/opt/homelab/freshrss/postgres:/var/lib/postgresql/data"
          "/opt/homelab/freshrss/env:/run/freshrss-env:ro"
        ];
        environment = {
          TZ = "America/New_York";
          POSTGRES_DB = "freshrss";
          POSTGRES_USER = "freshrss_usr";
          POSTGRES_PASSWORD_FILE = "/run/freshrss-env/postgres-password";
        };
      };

      homelab-freshrss = {
        image = "freshrss/freshrss:1.29.1";
        networks = freshrssNetworks;
        ports = ["${bindIp}:${toString services.freshrss.port}:80"];
        volumes = [
          "/opt/homelab/freshrss/data:/var/www/FreshRSS/data"
          "/opt/homelab/freshrss/extensions:/var/www/FreshRSS/extensions"
        ];
        environment = {
          TZ = "America/New_York";
          CRON_MIN = "*/15";
        };
      };

      homelab-tubearchivist-es = {
        image = "docker.elastic.co/elasticsearch/elasticsearch:8.19.20";
        networks = tubearchivistNetworks;
        volumes = ["/opt/homelab/tubearchivist/es:/usr/share/elasticsearch/data"];
        environment = {
          "cluster.name" = "tubearchivist";
          "discovery.type" = "single-node";
          "xpack.security.enabled" = "false";
          "xpack.security.http.ssl.enabled" = "false";
          "xpack.security.transport.ssl.enabled" = "false";
          "path.repo" = "/usr/share/elasticsearch/data/snapshot";
          ES_JAVA_OPTS = "-Xms512m -Xmx512m";
        };
      };

      homelab-tubearchivist-redis = {
        image = "redis:8.0.2-alpine";
        networks = tubearchivistNetworks;
        volumes = ["/opt/homelab/tubearchivist/redis:/data"];
      };

      homelab-tubearchivist = {
        image = "bbilly1/tubearchivist:v0.5.12";
        networks = tubearchivistNetworks;
        ports = ["${bindIp}:${toString services.tubearchivist.port}:8000"];
        volumes = [
          "${media.mountPoint}/youtube:/youtube"
          "/opt/homelab/tubearchivist/cache:/cache"
        ];
        # The env file supplies the time zone.
        environmentFiles = [config.sops.secrets.homelab_tubearchivist_env.path];
        environment = {
          ES_URL = "http://homelab-tubearchivist-es:9200";
          REDIS_CON = "redis://homelab-tubearchivist-redis:6379";
          TA_CACHE_DIR = "/cache";
          TA_MEDIA_DIR = "/youtube";
          TA_BACKEND_PORT = "8080";
          TA_LOGIN_AUTH_MODE = "forwardauth";
          # Django's ASGI middleware adds the HTTP_ prefix.
          TA_AUTH_PROXY_USERNAME_HEADER = "REMOTE_USER";
        };
      };
    };

    systemd.services = {
      docker-homelab-freshrss = rec {
        wants = ["docker-homelab-freshrss-db.service"];
        after = wants;
      };
      docker-homelab-tubearchivist = rec {
        wants = ["docker-homelab-tubearchivist-es.service" "docker-homelab-tubearchivist-redis.service"];
        after = wants;
        unitConfig.RequiresMountsFor = media.mountPoint;
      };
    };
  };
}
