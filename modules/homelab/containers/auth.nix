{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  inherit (cfg.topology) services;
  inherit (cfg.topology.network) publicDomain;
  inherit (config.sops) secrets;
  authUrl = "https://auth.${publicDomain}";
  adminApps = [
    "sonarr"
    "radarr"
    "prowlarr"
    "sabnzbd"
    "chaptarr"
    "tubearchivist"
    "syncthing"
    "adguard"
    "autocaliweb"
    "freshrss"
    "uptimekuma"
    "maple"
    "brother"
  ];
  familyApps = ["music" "teddycloud"];
  appAccess = groups: app: let
    prefix = "TINYAUTH_APPS_${lib.toUpper app}_OAUTH";
  in [
    (lib.nameValuePair "${prefix}_WHITELIST" "/.*/")
    (lib.nameValuePair "${prefix}_GROUPS" groups)
  ];
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    virtualisation.oci-containers.containers = {
      homelab-pocket-id = {
        image = "ghcr.io/pocket-id/pocket-id:v2.19.3@sha256:189e03bb73bb86d7108fe81cbe2237c408cff2176b14cd7a39cc12a2ee8b2762";
        user = "1000:1000";
        ports = ["127.0.0.1:${toString services.pocketId.port}:1411"];
        volumes = ["/opt/homelab/pocket-id/data:/app/data"];
        environmentFiles = [secrets.homelab_pocketid_env.path];
        extraOptions = [
          "--add-host=host.docker.internal:host-gateway"
          "--health-cmd=wget -q -O /dev/null http://127.0.0.1:1411/healthz"
          "--health-interval=30s"
          "--health-timeout=5s"
          "--health-retries=3"
          "--health-start-period=10s"
        ];
        environment = {
          APP_URL = authUrl;
          TRUST_PROXY = "true";
          ANALYTICS_DISABLED = "true";
          OTEL_SERVICE_NAME = "pocket-id";
          OTEL_TRACES_EXPORTER = "otlp";
          OTEL_EXPORTER_OTLP_PROTOCOL = "http/protobuf";
          OTEL_EXPORTER_OTLP_ENDPOINT = "http://host.docker.internal:14318";
        };
      };

      homelab-tinyauth = {
        image = "ghcr.io/tinyauthapp/tinyauth:v5.2.0@sha256:220aa235c76393a73fece831d7ba967b8698d3907fd8e3c4c952f699c7b142a5";
        user = "1000:1000";
        ports = ["127.0.0.1:${toString services.tinyauth.port}:3000"];
        volumes = ["/opt/homelab/tinyauth/data:/data"];
        environmentFiles = [secrets.homelab_tinyauth_env.path];
        environment =
          {
            TINYAUTH_ANALYTICS_ENABLED = "false";
            TINYAUTH_AUTH_ACLS_POLICY = "deny";
            TINYAUTH_AUTH_SECURECOOKIE = "true";
            TINYAUTH_LABELPROVIDER = "none";
            TINYAUTH_OAUTH_AUTOREDIRECT = "pocketid";
            # Tinyauth checks the email allowlist before the app group.
            TINYAUTH_OAUTH_PROVIDERS_POCKETID_WHITELIST = "/.*/";
          }
          // lib.listToAttrs (lib.concatMap (appAccess "admins") adminApps
            ++ lib.concatMap (appAccess "admins,family") familyApps);
      };

      homelab-trilium = {
        image = "triliumnext/trilium:v0.108.0@sha256:2d4031c311d6395efddd29a006f2c4fab6b785aea35773ad0357d74c5fe90c43";
        ports = ["127.0.0.1:${toString services.trilium.port}:8080"];
        volumes = ["/opt/homelab/trilium/data:/home/node/trilium-data"];
        environmentFiles = [secrets.homelab_trilium_oidc_env.path];
        environment = {
          TRILIUM_OAUTH_BASE_URL = "https://notes.${publicDomain}";
          TRILIUM_OAUTH_ISSUER_BASE_URL = authUrl;
          TRILIUM_OAUTH_ISSUER_NAME = "Pocket ID";
        };
      };
    };
  };
}
