{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  version = "8.0.75";
  port = 8317;

  # The no-plugin build is static, so it runs on NixOS without patching.
  cliproxyapi = pkgs.stdenvNoCC.mkDerivation {
    pname = "cliproxyapi";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_linux_amd64_no-plugin.tar.gz";
      hash = "sha256-b4Fr5b46RYkbu2iVS3UUCH5XXLTF9OVT/LHdTCfCUlA=";
    };
    sourceRoot = ".";
    installPhase = ''
      install -Dm755 cli-proxy-api $out/bin/cli-proxy-api
    '';
    meta.mainProgram = "cli-proxy-api";
  };

  stateDir = "/var/lib/cliproxyapi";
  stateConfig = "${stateDir}/config.yaml";
  authDir = "${stateDir}/auth";
  template = config.sops.templates."cliproxyapi-config.yaml";

  # T3's usage view groups accounts by email, so two Claude orgs on one login
  # show as one bar. Each token refresh writes the real email back, so a timer
  # sets these labels again. A path unit on the auth dir hits the start limit,
  # because the hub writes kv.db, locks, and logs there all the time.
  emailLabels = {
    "83484a18-ddf6-4634-ad1e-4eac7f1c91e8" = "michael.vessia@personal.ultra";
  };

  relabel = pkgs.writeShellApplication {
    name = "cliproxyapi-relabel";
    runtimeInputs = [pkgs.jq pkgs.coreutils];
    text = ''
      labels=${lib.escapeShellArg (builtins.toJSON emailLabels)}
      for f in ${authDir}/claude-*.json; do
        [ -e "$f" ] || continue
        want=$(jq -r --argjson l "$labels" '$l[.organization_uuid // ""] // empty' "$f")
        [ -n "$want" ] || continue
        [ "$(jq -r '.email' "$f")" = "$want" ] && continue
        tmp="$f.relabel.tmp"
        install -m600 /dev/null "$tmp"
        jq --arg e "$want" '.email = $e' "$f" > "$tmp"
        mv "$tmp" "$f"
      done
    '';
  };
in {
  environment.systemPackages = [cliproxyapi];
  homelab.backups.paths = [authDir];

  users.groups.cliproxyapi = {};
  users.users.cliproxyapi = {
    isSystemUser = true;
    group = "cliproxyapi";
    home = stateDir;
  };
  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 cliproxyapi cliproxyapi -"
    "d ${authDir} 0700 cliproxyapi cliproxyapi -"
  ];

  sops.secrets = {
    cliproxyapi_access_key.sopsFile = inputs.nixos-secrets + "/secrets/cliproxy.yaml";
    cliproxyapi_management_key.sopsFile = config.homelab.backups.sopsFile;
  };
  sops.templates."cliproxyapi-config.yaml" = {
    owner = "cliproxyapi";
    group = "cliproxyapi";
    mode = "0400";
    restartUnits = ["cliproxyapi.service"];
    content = lib.generators.toYAML {} {
      config-version = 8;
      server = {
        host = "127.0.0.1";
        inherit port;
        trusted-proxies = ["127.0.0.1" "::1"];
      };
      management = {
        allow-remote = true;
        secret-key = config.sops.placeholder.cliproxyapi_management_key;
      };
      access.api-keys = [config.sops.placeholder.cliproxyapi_access_key];
      routing = {
        strategy = "round-robin";
        # Accounts keep separate prompt caches, so a thread stays on one account.
        session-affinity = true;
        session-affinity-ttl = "1h";
        retry = {
          request-retry = 3;
          max-retry-interval = 30;
        };
      };
      oauth.auth-dir = authDir;
    };
  };

  systemd.services.cliproxyapi = {
    description = "CLIProxyAPI hub";
    wantedBy = ["multi-user.target"];
    after = ["network-online.target" "tailscaled.service" "homelab-tailscale-serve.service"];
    wants = ["network-online.target" "tailscaled.service"];
    serviceConfig = {
      User = "cliproxyapi";
      Group = "cliproxyapi";
      # CLIProxyAPI hashes the management key and rewrites the config on start.
      ExecStartPre = "${pkgs.coreutils}/bin/install -Dm600 ${template.path} ${stateConfig}";
      ExecStart = "${lib.getExe cliproxyapi} -config ${stateConfig}";
      ExecStartPost = "+${lib.getExe config.services.tailscale.package} serve --bg --https=${toString port} http://127.0.0.1:${toString port}";
      Restart = "always";
      RestartSec = 5;
    };
  };

  systemd.services.cliproxyapi-relabel = {
    description = "Set CLIProxyAPI account email labels";
    serviceConfig = {
      Type = "oneshot";
      User = "cliproxyapi";
      Group = "cliproxyapi";
      ExecStart = lib.getExe relabel;
    };
  };

  systemd.timers.cliproxyapi-relabel = {
    description = "Set CLIProxyAPI account email labels every minute";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnActiveSec = "0";
      OnUnitActiveSec = "1min";
      AccuracySec = "10s";
    };
  };
}
