{
  config,
  pkgs,
  ...
}: {
  imports = [
    ./desktop/niri.nix
    ./hardware/printing.nix
    ./homelab-ca/nixos.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Allow logged-in desktop users to create uinput virtual input devices (e.g. hex-hotkeyd).
  boot.kernelModules = ["uinput"];
  services.udev.extraRules = ''
    KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
  '';

  networking.networkmanager.enable = true;

  time.timeZone = "America/New_York";

  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # Password manager (system-level so polkit links its action policy)
    bitwarden-desktop
  ];

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  users.users.michaelvessia = {
    isNormalUser = true;
    description = "Michael Vessia";
    extraGroups = ["networkmanager" "wheel" "docker" "input"];
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;
  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    extra-substituters = [
      "https://ghostty.cachix.org"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "ghostty.cachix.org-1:QB389yTa6gTyneehvqG58y0WnHjQOqgnA+wBnpWWxns="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  # https://github.com/NixOS/nixos-hardware/tree/master/framework/13-inch/12th-gen-intel
  services.fwupd.enable = true;

  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
  };

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  # Keep the homelab subnet route enabled after reboots and Tailscale updates.
  systemd.services.tailscale-accept-routes = {
    description = "Accept Tailscale subnet routes";
    after = ["tailscaled.service"];
    wants = ["tailscaled.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.tailscale}/bin/tailscale set --accept-routes=true
    '';
  };

  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 7d --keep 3";
    flake = "/home/michaelvessia/nixos-config";
  };

  # nix-ld - run dynamically linked binaries (e.g., workerd for Cloudflare dev)
  programs.nix-ld.enable = true;
}
