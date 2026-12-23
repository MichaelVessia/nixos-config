{
  config,
  inputs,
  pkgs,
  ...
}: let
  sshKeys = import ../../modules/ssh-keys.nix;
  # The shared pkgs-unstable does not allow unfree packages, which the CUDA
  # build of Sunshine needs.
  pkgs-unstable-unfree = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
in {
  imports = [
    ../../modules/ssh-server.nix
    ./hardware-configuration.nix
    ../../modules/desktop-system.nix
    ../../modules/agent-memory.nix
    ../../modules/host-metrics.nix
  ];

  networking.hostName = "forge";
  system.stateVersion = "26.05";

  # Trust this host's portless CA for local portless HTTPS dev. `portless trust`
  # cannot update the NixOS trust store. Replace the file if ~/.portless/ca.pem changes.
  security.pki.certificateFiles = [./portless-ca.crt];

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings.PermitRootLogin = "prohibit-password";
  };
  networking.firewall.interfaces = {
    enp5s0.allowedTCPPorts = [22];
    tailscale0.allowedTCPPorts = [22];
  };
  # deploy-rs logs in as root from the machines in this node's deploy groups.
  users.users.root.openssh.authorizedKeys.keys = sshKeys.framework13.nixos;
  users.users.michaelvessia = {
    # Keeps T3 Code's systemd user service running without a login session.
    linger = true;
    openssh.authorizedKeys.keys = sshKeys.framework13.nixos;
  };

  # The desktop is already on the advertised homelab subnet. Accepting that
  # route sends LAN replies through Tailscale instead of the Ethernet interface.
  services.tailscale.extraSetFlags = [
    "--accept-routes=false"
    "--operator=michaelvessia"
  ];
  systemd.services.tailscale-accept-routes.enable = false;

  # Steam gaming client (scoped to forge gaming/streaming desktop)
  programs.steam.enable = true;

  # Game streaming host for Moonlight clients (Fire TV). NVENC needs the CUDA
  # build, which nixpkgs disables by default. Take it from unstable for
  # security fixes that 26.05 does not have. Use Wayland screencopy capture
  # on niri without the CAP_SYS_ADMIN wrapper.
  services.sunshine = {
    enable = true;
    package = pkgs-unstable-unfree.sunshine.override {cudaSupport = true;};
    autoStart = true;
    capSysAdmin = false;
    openFirewall = true;
    settings = {
      capture = "wlr";
      encoder = "nvenc";
      nvenc_preset = 1;
      nvenc_spatial_aq = "disabled";
      # Allow pairing and admin POSTs through Tailscale Serve (port 47991 to
      # avoid colliding with Sunshine's 0.0.0.0:47990 bind at boot).
      csrf_allowed_origins = "https://forge.bison-gray.ts.net:47991";
      # Stream the ONN monitor. Sessions match by output name, not by index.
      output_name = "DP-2";
      # niri opens windows and sends controller input on the focused monitor.
      global_prep_cmd = builtins.toJSON [
        {
          do = "niri msg action focus-monitor DP-2";
          undo = "";
        }
      ];
    };
  };

  # NVIDIA PCI device 10de:1e84 (Turing). Use the proprietary driver with Wayland modesetting.
  services.xserver.videoDrivers = ["nvidia"];
  hardware.nvidia = {
    modesetting.enable = true;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
}
