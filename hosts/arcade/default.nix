{
  lib,
  pkgs,
  username,
  ...
}: let
  sshKeys = import ../../modules/ssh-keys.nix;
  personalSshKeys = sshKeys.framework13.nixos ++ sshKeys.forge.nixos;
in {
  imports = [
    # Keep the Mini S disk layout for the cutover from foundry.
    ../foundry/hardware-configuration.nix
    ../../modules/ssh-server.nix
    ../../modules/homelab-ca/nixos.nix
    ../../modules/host-metrics.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "arcade";
  networking.networkmanager.enable = true;
  networking.firewall.allowedUDPPorts = [5353];
  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";

  systemd.targets = lib.genAttrs ["sleep" "suspend" "hibernate" "hybrid-sleep"] (_: {
    enable = false;
  });

  hardware.enableRedistributableFirmware = true;
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [intel-media-driver vpl-gpu-rt];
  };

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings.General = {
      FastConnectable = true;
      JustWorksRepairing = "always";
    };
    input.General = {
      ClassicBondedOnly = false;
      UserspaceHID = true;
    };
  };
  hardware.xpadneo.enable = true;
  hardware.xone.enable = true;
  services.udev.packages = [pkgs.game-devices-udev-rules];

  services.cage = {
    enable = true;
    user = username;
    program = lib.getExe pkgs.moonlight-qt;
    environment = {
      QT_QPA_PLATFORM = "wayland";
      LIBVA_DRIVER_NAME = "iHD";
    };
  };
  systemd.services."cage-tty1".serviceConfig = {
    Restart = "always";
    RestartSec = 2;
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
  };
  users.users.root.openssh.authorizedKeys.keys = personalSshKeys;
  users.users.${username} = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = ["wheel" "networkmanager" "video" "render" "input" "audio"];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = personalSshKeys;
  };
  programs.zsh.enable = true;

  services.tailscale = {
    enable = true;
    extraSetFlags = ["--accept-routes=false" "--operator=${username}"];
  };

  environment.enableAllTerminfo = true;
  environment.systemPackages = with pkgs; [moonlight-qt libva-utils intel-gpu-tools nano];

  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    accept-flake-config = true;
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
  };

  system.stateVersion = "26.05";
}
