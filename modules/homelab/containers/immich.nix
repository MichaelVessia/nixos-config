{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp;
  inherit (cfg.topology) services;
  inherit (cfg.topology.nas.mounts) photo photoUpload;
  networks = ["homelab-immich"];
  timezone = "America/New_York";
  photoVolumes = map (mount: "${mount.mountPoint}:${mount.mountPoint}${lib.optionalString mount.readOnly ":ro"}") [
    photo
    photoUpload
  ];
  json = pkgs.formats.json {};
  # The first album for each TV, which is also its URL path. After the first
  # start, `kiosk-album` changes the albums in /opt/homelab/immich-kiosk.
  kioskDefaultAlbums = json.generate "immich-kiosk-albums.json" {
    upstairs = "3ffb5931-ef84-4577-b2a8-1ddc36d4f229";
    downstairs = "3ffb5931-ef84-4577-b2a8-1ddc36d4f229";
  };
  # JSON is valid YAML. `kiosk-album` adds the redirect for each TV.
  kioskConfig = json.generate "immich-kiosk-config.json" {
    immich_url = "http://homelab-immich-server:2283";
    # Links and QR codes open outside the container network.
    immich_external_url = "https://immich.${cfg.topology.network.publicDomain}";
    show_time = false;
    show_date = false;
    duration = 10;
    disable_screensaver = true;
    optimize_images = true;
    use_gpu = true;
    albums = ["shared"];
    album_order = "random";
    memories = false;
    show_videos = true;
    live_photos = false;
    show_progress_bar = false;
    hide_cursor = true;
    background_blur = true;
    theme = "fade";
    layout = "single";
    sleep_start = "23:00";
    sleep_end = "06:00";
    sleep_icon = false;
    transition = "fade";
    fade_transition_duration = 1;
    image_fit = "contain";
    show_image_date = true;
    image_date_format = "MMM D, YYYY";
    show_image_location = true;
    hide_countries = ["United States of America" "United States"];
    show_owner = false;
    show_album_name = false;
    more_info.display = false;
    kiosk = {
      port = 3000;
      behind_proxy = true;
      disable_url_queries = false;
      watch_config = true;
    };
  };
  kioskAlbum = pkgs.writeShellApplication {
    name = "kiosk-album";
    runtimeInputs = with pkgs; [coreutils curl gnused jq];
    runtimeEnv = {
      KIOSK_BASE_CONFIG = kioskConfig;
      KIOSK_DEFAULT_ALBUMS = kioskDefaultAlbums;
      KIOSK_ENV_FILE = config.sops.secrets.homelab_immich_kiosk_env.path;
      IMMICH_URL = "http://${bindIp}:${toString services.immich.port}";
    };
    text = builtins.readFile ./kiosk-album.sh;
  };
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    environment.systemPackages = [kioskAlbum];

    virtualisation.oci-containers.containers = {
      homelab-immich-db = {
        image = "ghcr.io/immich-app/postgres:16-vectorchord1.1.1-pgvector0.8.7@sha256:bc8140e716c7e3a0984f3f79b551ccf7fb223289890f66f9c3f4b0df24911775";
        inherit networks;
        extraOptions = ["--shm-size=128m"];
        volumes = [
          "/opt/homelab/immich/postgres:/var/lib/postgresql/data"
          "/opt/homelab/immich/env:/run/immich-env:ro"
        ];
        environment = {
          TZ = timezone;
          POSTGRES_USER = "immich";
          POSTGRES_DB = "immich";
          POSTGRES_PASSWORD_FILE = "/run/immich-env/postgres-password";
          POSTGRES_INITDB_ARGS = "--data-checksums";
        };
      };

      homelab-immich-redis = {
        image = "redis:8.0.2-alpine";
        inherit networks;
        volumes = ["/opt/homelab/immich/redis:/data"];
      };

      homelab-immich-ml = {
        image = "ghcr.io/immich-app/immich-machine-learning:v3.3.0";
        inherit networks;
        volumes = ["/var/cache/homelab/immich-ml:/cache"];
        environment = {
          TZ = timezone;
          MACHINE_LEARNING_CACHE_FOLDER = "/cache";
        };
      };

      homelab-immich-server = {
        image = "ghcr.io/immich-app/immich-server:v3.3.0";
        inherit networks;
        ports = ["${bindIp}:${toString services.immich.port}:2283"];
        volumes = photoVolumes;
        environmentFiles = [config.sops.secrets.homelab_immich_env.path];
        environment = {
          TZ = timezone;
          DB_HOSTNAME = "homelab-immich-db";
          DB_USERNAME = "immich";
          DB_DATABASE_NAME = "immich";
          DB_VECTOR_EXTENSION = "vectorchord";
          REDIS_HOSTNAME = "homelab-immich-redis";
          IMMICH_MACHINE_LEARNING_URL = "http://homelab-immich-ml:3003";
          IMMICH_MEDIA_LOCATION = photoUpload.mountPoint;
        };
      };

      homelab-immich-kiosk = {
        image = "ghcr.io/damongolding/immich-kiosk:0.44.2";
        inherit networks;
        ports = ["${cfg.hostIp}:${toString services.kiosk.port}:3000"];
        # A directory mount, because a file mount keeps the old file after a replace.
        volumes = ["/run/immich-kiosk:/config:ro"];
        environmentFiles = [config.sops.secrets.homelab_immich_kiosk_env.path];
        environment = {
          LANG = "en_US";
          TZ = timezone;
        };
      };
    };

    systemd.services = {
      docker-homelab-immich-server = rec {
        wants = ["docker-homelab-immich-db.service" "docker-homelab-immich-redis.service" "docker-homelab-immich-ml.service"];
        after = wants;
        unitConfig.RequiresMountsFor = [photo.mountPoint photoUpload.mountPoint];
      };
      docker-homelab-immich-kiosk = rec {
        wants = ["docker-homelab-immich-server.service"];
        after = wants;
        serviceConfig.ExecStartPre = lib.mkBefore ["${lib.getExe kioskAlbum} render"];
      };
    };
  };
}
