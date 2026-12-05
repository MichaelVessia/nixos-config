{
  config,
  lib,
  ...
}: let
  cfg = config.homelab;
  networks = [
    "homelab-media"
    "homelab-freshrss"
    "homelab-tubearchivist"
    "homelab-immich"
    "homelab-executor"
    "homelab-paperless"
  ];
  docker = lib.getExe config.virtualisation.docker.package;
  containers = lib.filterAttrs (name: _: name == "garage-frame" || lib.hasPrefix "homelab-" name) config.virtualisation.oci-containers.containers;
in {
  config = lib.mkIf (cfg.enable && cfg.containers.enable) {
    systemd.services =
      lib.listToAttrs (map (network:
        lib.nameValuePair "docker-network-${network}" {
          description = "Docker bridge network ${network}";
          wantedBy = ["multi-user.target"];
          after = ["docker.service"];
          requires = ["docker.service"];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            if ! ${docker} network inspect ${network} >/dev/null 2>&1; then
              ${docker} network create --driver=bridge ${network}
            fi
          '';
        })
      networks)
      // lib.mapAttrs' (_: container: let
        networkUnits = map (network: "docker-network-${network}.service") (lib.intersectLists networks container.networks);
      in
        lib.nameValuePair container.serviceName {
          after = networkUnits;
          wants = networkUnits;
          requires = ["docker.service"];
          partOf = ["docker.service"];
          serviceConfig.Restart = lib.mkForce "always";
        })
      containers;
  };
}
