{
  lib,
  pkgs,
  username,
  ...
}: {
  imports = [
    ../../modules/ssh-server.nix
    ./hardware-configuration.nix
    ../../modules/homelab-ca/nixos.nix
    ../../modules/agent-memory.nix
    ../../modules/host-metrics.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "foundry";
  networking.hosts."100.97.48.31" = [
    "home.vessia.net"
    "homepage.home.vessia.net"
    "maple.home.vessia.net"
    "login.home.vessia.net"
    "notes.home.vessia.net"
    "auth.home.vessia.net"
  ];
  networking.networkmanager.enable = true;
  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
  };

  # deploy-rs logs in as root from the machines in this node's deploy groups.
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIObTdZXSO7j+J+1CKMgpcKvPPhCEZh1c4FT0hNuYTu1r michaelvessia@framework13"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINhZQaY3xFx3zMord/MUJhPbHur1sVZDkJLNWz9XIZXU michael.vessia@flosports.tv"
  ];

  users.users.${username} = {
    isNormalUser = true;
    # Keep the UID from the original foundry user so existing files stay owned.
    uid = 1000;
    description = "Foundry development user";
    extraGroups = ["wheel" "networkmanager" "docker"];
    shell = pkgs.zsh;
    # Keeps T3 Code's systemd user service running without a login session.
    linger = true;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIObTdZXSO7j+J+1CKMgpcKvPPhCEZh1c4FT0hNuYTu1r michaelvessia@framework13"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINhZQaY3xFx3zMord/MUJhPbHur1sVZDkJLNWz9XIZXU michael.vessia@flosports.tv"
    ];
  };

  networking.firewall.interfaces.tailscale0 = {
    # mosh sessions survive foundry stalls and client network changes.
    allowedUDPPortRanges = [
      {
        from = 60000;
        to = 61000;
      }
    ];
  };

  # Open mosh only on the tailnet, not on the LAN.
  programs.mosh = {
    enable = true;
    openFirewall = false;
  };

  # The CLIProxyAPI hub serves every other machine, so foundry never sleeps.
  systemd.targets = lib.genAttrs ["sleep" "suspend" "hibernate" "hybrid-sleep"] (_: {
    enable = false;
  });

  services.tailscale = {
    enable = true;
    # Lets T3 Code configure Tailscale Serve without root.
    extraSetFlags = ["--operator=${username}"];
  };

  # Project checks, such as flobot's check:runtime, need a Docker daemon.
  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
  };

  # T3 Code's SSH backend runs its downloaded generic-Linux release binary.
  programs.nix-ld.enable = true;
  # Cypress's downloaded Electron binary, used by repository E2E suites.
  programs.nix-ld.libraries = with pkgs; [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libGL
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxshmfence
    libxtst
    mesa
    nspr
    nss
    pango
    systemd
  ];

  programs.zsh.enable = true;
  # Cypress starts Xvfb itself for headless runs.
  environment.systemPackages = [pkgs.nano pkgs.xorg-server];
  # SSH clients such as Ghostty need their terminfo for correct line editing.
  environment.enableAllTerminfo = true;
  systemd.tmpfiles.rules = [
    # T3 worktrees and Git worktree metadata store absolute paths from the old home.
    "L /home/foundry - - - - /home/${username}"
  ];

  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    accept-flake-config = true;
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
  };

  programs.nh = {
    enable = true;
    flake = "/home/${username}/nixos-config";
  };

  system.stateVersion = "26.05";
}
