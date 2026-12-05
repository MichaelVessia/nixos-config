{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.containers) bindIp enableDri mediaPuid mediaPgid;
  inherit (cfg.topology) services;
  inherit (cfg.topology.nas.mounts) media calibreLibrary;
  networks = ["homelab-media"];
  mediaMode = lib.optionalString media.readOnly ":ro";
  libraryMode = lib.optionalString calibreLibrary.readOnly ":ro";
  mediaVolume = "${media.mountPoint}:/mnt/media${mediaMode}";
  ingestPath = "${media.mountPoint}/book-ingest";
  seerrCaPath = "/etc/seerr/caddy-local-root.crt";
  mediaEnvironment = {
    TZ = "America/New_York";
    PUID = mediaPuid;
    PGID = mediaPgid;
  };
  mediaMountUnits =
    lib.genAttrs [
      "docker-homelab-sabnzbd"
      "docker-homelab-prowlarr"
      "docker-homelab-sonarr"
      "docker-homelab-radarr"
      "docker-homelab-chaptarr"
      "docker-homelab-jellyfin"
    ] (_: {
      unitConfig.RequiresMountsFor = media.mountPoint;
    });
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      homelab-sabnzbd = {
        image = "lscr.io/linuxserver/sabnzbd:5.1.2";
        inherit networks;
        ports = ["${bindIp}:${toString services.sabnzbd.port}:8080"];
        volumes = ["/opt/homelab/sabnzbd/config:/config" mediaVolume];
        environment = mediaEnvironment;
      };

      homelab-prowlarr = {
        image = "lscr.io/linuxserver/prowlarr:version-2.5.2.5491";
        inherit networks;
        ports = ["${bindIp}:${toString services.prowlarr.port}:9696"];
        volumes = [
          "/opt/homelab/prowlarr/config:/config"
          "${media.mountPoint}:/media${mediaMode}"
        ];
        environment = mediaEnvironment;
      };

      homelab-sonarr = {
        image = "lscr.io/linuxserver/sonarr:version-4.0.19.2979";
        inherit networks;
        ports = ["${bindIp}:${toString services.sonarr.port}:8989"];
        volumes = ["/opt/homelab/sonarr/config:/config" mediaVolume];
        environment = mediaEnvironment;
      };

      homelab-radarr = {
        image = "lscr.io/linuxserver/radarr:version-6.3.0.10514";
        inherit networks;
        ports = ["${bindIp}:${toString services.radarr.port}:7878"];
        volumes = ["/opt/homelab/radarr/config:/config" mediaVolume];
        environment = mediaEnvironment;
      };

      homelab-seerr = {
        image = "ghcr.io/seerr-team/seerr:preview-new-oidc@sha256:2b714a6d17590b554d388d70adc6c4ea6507d9367c23eb42e4319693b55aa054";
        inherit networks;
        user = "${mediaPuid}:${mediaPgid}";
        ports = ["${bindIp}:${toString services.seerr.port}:5055"];
        volumes = [
          "/opt/homelab/seerr/config:/app/config"
          "/opt/homelab/ca/caddy-local-root.crt:${seerrCaPath}:ro"
        ];
        extraOptions = ["--init"];
        environment = mediaEnvironment // {NODE_EXTRA_CA_CERTS = seerrCaPath;};
      };

      homelab-chaptarr = {
        image = "chaptarr/chaptarr:0.9.1000";
        inherit networks;
        ports = ["${bindIp}:${toString services.chaptarr.port}:8789"];
        volumes = [
          "/opt/homelab/chaptarr/config:/config"
          mediaVolume
          "/etc/homelab/chaptarr-to-autocaliweb:/usr/local/bin/chaptarr-to-autocaliweb:ro"
        ];
        environment = mediaEnvironment;
      };

      homelab-autocaliweb = {
        image = "gelbphoenix/autocaliweb:v0.12.12";
        inherit networks;
        ports = ["${bindIp}:${toString services.autocaliweb.port}:8083"];
        volumes = [
          "/opt/homelab/autocaliweb/config:/config"
          "${calibreLibrary.mountPoint}/Calibre Library:/calibre-library${libraryMode}"
          "${ingestPath}:/book-ingest${mediaMode}"
          "${ingestPath}:/acw-book-ingest${mediaMode}"
        ];
        environment = mediaEnvironment;
      };

      homelab-jellyfin = {
        image = "jellyfin/jellyfin:12.2.20261005-225228";
        inherit networks;
        user = "${mediaPuid}:${mediaPgid}";
        ports = ["${cfg.hostIp}:${toString services.jellyfin.port}:8096"];
        volumes = [
          "/opt/homelab/jellyfin/data:/var/lib/jellyfin"
          "/opt/homelab/jellyfin/etc:/etc/jellyfin"
          "/var/cache/homelab/jellyfin:/cache"
          mediaVolume
        ];
        devices = lib.optional enableDri "/dev/dri:/dev/dri";
        environment = {
          TZ = "America/New_York";
          JELLYFIN_DATA_DIR = "/var/lib/jellyfin";
          JELLYFIN_CONFIG_DIR = "/etc/jellyfin";
          JELLYFIN_CACHE_DIR = "/cache";
          JELLYFIN_LOG_DIR = "/var/lib/jellyfin/log";
        };
      };
    };

    systemd.services =
      mediaMountUnits
      // {
        docker-homelab-autocaliweb.unitConfig.RequiresMountsFor = [
          media.mountPoint
          calibreLibrary.mountPoint
        ];
      };
  };
}
