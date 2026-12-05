{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp;
  inherit (cfg.topology.network) domain publicDomain;
  inherit (cfg.topology.nas.mounts) documents;
  networks = ["homelab-paperless"];
  timezone = "America/New_York";
  envVolume = "/opt/homelab/paperless/env:/run/paperless-env:ro";
  paperlessHost = "paperless.${publicDomain}";
  domainHosts = lib.unique [paperlessHost "paperless.${domain}"];
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      homelab-paperless-db = {
        image = "postgres:16.15-alpine";
        inherit networks;
        volumes = [
          "/opt/homelab/paperless/postgres:/var/lib/postgresql/data"
          envVolume
        ];
        environment = {
          TZ = timezone;
          POSTGRES_DB = "paperless";
          POSTGRES_USER = "paperless";
          POSTGRES_PASSWORD_FILE = "/run/paperless-env/postgres-password";
        };
      };

      homelab-paperless-redis = {
        image = "redis:8.0.2-alpine";
        inherit networks;
        volumes = ["/opt/homelab/paperless/redis:/data"];
      };

      homelab-paperless = {
        image = "ghcr.io/paperless-ngx/paperless-ngx:2.20.15";
        inherit networks;
        ports = ["${bindIp}:${toString cfg.topology.services.paperless.port}:8000"];
        volumes = [
          "/opt/homelab/paperless/data:/usr/src/paperless/data"
          "/opt/homelab/paperless/media:/usr/src/paperless/media"
          "/opt/homelab/paperless/export:/usr/src/paperless/export"
          "${documents.mountPoint}/paperless-consume:/usr/src/paperless/consume"
          envVolume
        ];
        environmentFiles = [config.sops.secrets.homelab_paperless_env.path];
        environment = {
          TZ = timezone;
          USERMAP_UID = "0";
          USERMAP_GID = "0";
          PAPERLESS_TIME_ZONE = timezone;
          PAPERLESS_OCR_LANGUAGE = "eng";
          PAPERLESS_REDIS = "redis://homelab-paperless-redis:6379";
          PAPERLESS_DBHOST = "homelab-paperless-db";
          PAPERLESS_DBNAME = "paperless";
          PAPERLESS_DBUSER = "paperless";
          PAPERLESS_URL = "https://${paperlessHost}";
          PAPERLESS_ALLOWED_HOSTS = lib.concatStringsSep "," (lib.unique (domainHosts ++ [cfg.hostIp "localhost" "127.0.0.1"]));
          PAPERLESS_CSRF_TRUSTED_ORIGINS = lib.concatMapStringsSep "," (host: "https://${host}") domainHosts;
          PAPERLESS_APPS = "allauth.socialaccount.providers.openid_connect";
          PAPERLESS_SOCIALACCOUNT_PROVIDERS_FILE = "/run/paperless-env/oidc.json";
          PAPERLESS_SOCIAL_AUTO_SIGNUP = "true";
          PAPERLESS_SOCIALACCOUNT_ALLOW_SIGNUPS = "true";
          PAPERLESS_CONSUMER_POLLING = "30";
          PAPERLESS_CONSUMER_IGNORE_PATTERNS = ''[".DS_Store", "@eaDir/*", "._*"]'';
        };
      };
    };

    systemd.services.docker-homelab-paperless = rec {
      wants = ["docker-homelab-paperless-db.service" "docker-homelab-paperless-redis.service"];
      after = wants;
      unitConfig.RequiresMountsFor = documents.mountPoint;
    };
  };
}
