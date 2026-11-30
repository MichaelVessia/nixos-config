{
  config,
  lib,
  pkgs,
  utils,
  username,
  ...
}: let
  personalSshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIObTdZXSO7j+J+1CKMgpcKvPPhCEZh1c4FT0hNuYTu1r michaelvessia@framework13"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINXfbQ30QBeY6SUElJIU3ZSXo5cdpNkfVfr1PrgdSwlc michaelvessia@forge"
  ];
in {
  imports = [
    ../../modules/ssh-server.nix
    ./hardware-configuration.nix
    ./disko.nix
    ./music-assistant.nix
    ./telemetry.nix
    ./sentinel-dns-sync.nix
    ../../modules/homelab
    ../../modules/homelab-ca/nixos.nix
    ../../modules/host-metrics.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  hardware.enableRedistributableFirmware = true;
  hardware.graphics.enable = true;
  # Jellyfin runs as UID 100000 and needs access to the render node.
  services.udev.extraRules = ''
    KERNEL=="renderD*", MODE="0666"
  '';

  # Pin the onboard Realtek NIC by MAC so eno1 never drifts across kernels.
  systemd.network.links."10-eno1" = {
    matchConfig.MACAddress = "b0:41:6f:16:b1:95";
    linkConfig.Name = "eno1";
  };

  networking = {
    hostName = "hearth";
    useDHCP = false;
    interfaces.eno1.ipv4.addresses = [
      {
        address = "192.168.1.200";
        prefixLength = 24;
      }
      {
        address = config.homelab.topology.network.teddycloudMtls.address;
        prefixLength = 24;
      }
    ];
    defaultGateway = "192.168.1.1";
    nameservers = ["127.0.0.1" "1.1.1.1"];
  };
  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";

  systemd.targets = lib.genAttrs ["sleep" "suspend" "hibernate" "hybrid-sleep"] (_: {
    enable = false;
  });

  sops = {
    age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
    gnupg.sshKeyPaths = [];
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
  };

  users.users.root.openssh.authorizedKeys.keys = personalSshKeys;
  users.users.${username} = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = ["wheel" "docker" "video" "render"];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = personalSshKeys;
  };
  programs.zsh.enable = true;

  services.tailscale = {
    enable = true;
    extraSetFlags = ["--accept-routes=false" "--operator=${username}"];
  };

  homelab = {
    enable = true;
    role = "permanent";
    hostIp = "192.168.1.200";
    gpu = "amd";
    nfs.enable = true;
    backups = {
      enable = true;
      healthchecks.enable = true;
      heartbeat.enable = true;
    };
    frame.enable = true;
    apps.enable = true;
    githubRunner.enable = true;
    caddy = {
      enable = true;
      publicDomain = "home.vessia.net";
      aliasInterface = "eno1";
      legacyAliases = [
        {
          ip = "192.168.1.21";
          port = 8096;
          upstream = "192.168.1.200:8096";
        }
        {
          ip = "192.168.1.147";
          port = 8080;
          upstream = "192.168.1.200:8080";
        }
        {
          ip = "192.168.1.230";
          port = 3000;
          upstream = "192.168.1.200:3011";
        }
      ];
    };
    adguard.enable = true;
    tailscale = {
      enable = true;
      serveExecutor.enable = true;
    };
    homeassistant = {
      enable = true;
      parentInterface = "eno1";
      usbDevices = [
        {
          vendorId = "0658";
          productId = "0200";
        }
      ];
    };
  };

  # Serve only the work apps and their sign-in pages on the tailnet listener.
  services.caddy.virtualHosts."https://:8443".extraConfig = let
    domain = config.homelab.caddy.publicDomain;
    cert = config.security.acme.certs.${domain}.directory;
    services = config.homelab.topology.services;
  in ''
    bind 127.0.0.1
    tls ${cert}/fullchain.pem ${cert}/key.pem
    @homepage host ${domain} homepage.${domain}
    handle @homepage {
      reverse_proxy 127.0.0.1:${toString services.homepage.port}
    }
    @maple host maple.${domain}
    handle @maple {
      route {
        @ingest path /v1/metrics /v1/logs /v1/traces
        respond @ingest 403
        reverse_proxy https://${config.homelab.hostIp} {
          header_up Host maple.${domain}
          transport http {
            tls_server_name maple.${domain}
          }
        }
      }
    }
    @login host login.${domain}
    handle @login {
      reverse_proxy 127.0.0.1:${toString services.tinyauth.port}
    }
    @notes host notes.${domain}
    handle @notes {
      reverse_proxy 127.0.0.1:${toString services.trilium.port}
    }
    @auth host auth.${domain}
    handle @auth {
      reverse_proxy 127.0.0.1:${toString services.pocketId.port}
    }
    handle {
      respond 404
    }
  '';
  systemd.services.homelab-tailscale-serve.serviceConfig.ExecStartPost = "${lib.getExe config.services.tailscale.package} serve --bg --tcp=443 tcp://127.0.0.1:8443";

  environment.enableAllTerminfo = true;
  environment.systemPackages = with pkgs; [btrfs-progs curl git jq nano rsync vim];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.optimise.automatic = true;

  virtualisation.docker.autoPrune = {
    enable = true;
    dates = "weekly";
    flags = ["--all" "--filter=until=168h"];
  };
  # The default system prune can delete stopped containers and their images.
  systemd.services.docker-prune.serviceConfig.ExecStart = lib.mkForce [
    (utils.escapeSystemdExecArgs (
      [(lib.getExe config.virtualisation.docker.package) "image" "prune" "--force"]
      ++ config.virtualisation.docker.autoPrune.flags
    ))
  ];

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = ["/"];
  };

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    accept-flake-config = true;
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
  };

  system.stateVersion = "26.05";
}
