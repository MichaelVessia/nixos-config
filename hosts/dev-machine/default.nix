# EC2 Dev Machine from flocasts/floai's dev-machine Terraform module. First
# boot switches to this host without GitHub credentials, so it must not use
# private flake inputs. See the module README for the host contract.
{
  modulesPath,
  pkgs,
  username,
  ...
}: let
  sshKeys = import ../../modules/ssh-keys.nix;
in {
  imports = [
    "${modulesPath}/virtualisation/amazon-image.nix"
    ../../modules/ssh-server.nix
    ../../modules/agent-memory.nix
  ];

  networking.hostName = "dev-machine";
  # Docker veth link-local routes can capture EC2 metadata traffic.
  networking.dhcpcd.denyInterfaces = ["veth*"];
  time.timeZone = "America/New_York";

  users.users.${username} = {
    isNormalUser = true;
    description = "Dev Machine user";
    extraGroups = ["wheel" "docker"];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = sshKeys.flomac.nixos;
  };

  # The user has no password, so sudo cannot ask for one.
  security.sudo.wheelNeedsPassword = false;

  # Tailscale is the way in once the module's bootstrap access is off.
  # Disable Tailscale SSH so OpenSSH 10.6 handles port 22 with ssh-mldsa44-ed25519.
  services.openssh.enable = true;
  services.tailscale = {
    enable = true;
    openFirewall = true;
    # Send internet traffic out through the home gateway so services see a
    # residential IP. LAN access keeps VPC DNS direct.
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--ssh=false"
      "--exit-node=hearth"
      "--exit-node-allow-lan-access"
    ];
  };

  # Metadata belongs to this instance, even when an exit node owns the default route.
  systemd.services.ec2-metadata-route = {
    before = ["fetch-ec2-metadata.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.iproute2}/bin/ip rule add priority 5200 to 169.254.169.254/32 lookup main";
      ExecStop = "${pkgs.iproute2}/bin/ip rule del priority 5200 to 169.254.169.254/32 lookup main";
    };
  };
  systemd.services.fetch-ec2-metadata = {
    requires = ["ec2-metadata-route.service"];
    after = ["ec2-metadata-route.service"];
  };

  # The dev-machine module's workspace volume. Clones, worktrees, and agent
  # sessions go in /workspace/${username}, so a full workspace never fills the
  # root volume.
  fileSystems."/workspace" = {
    device = "/dev/sdf";
    fsType = "ext4";
    autoFormat = true;
    autoResize = true;
    options = ["nofail"];
  };
  systemd.services.dev-machine-workspace = {
    wantedBy = ["multi-user.target"];
    unitConfig.RequiresMountsFor = "/workspace";
    serviceConfig.Type = "oneshot";
    script = "install -d -m 0700 -o ${username} -g users /workspace/${username}";
  };

  # Project checks, such as flobot's check:runtime, need a Docker daemon.
  # Images and build cache grow fastest, so keep them on the workspace volume
  # and prune what is a week unused.
  virtualisation.docker = {
    enable = true;
    daemon.settings.data-root = "/workspace/docker";
    autoPrune = {
      enable = true;
      dates = "weekly";
      flags = ["--all" "--filter" "until=168h"];
    };
  };
  systemd.services.docker.unitConfig.RequiresMountsFor = "/workspace";

  # Agents can fill a volume in hours. Check every 15 minutes, log a warning
  # when a volume reaches 90%, and show it in each new interactive shell.
  systemd.services.disk-alert = {
    path = [pkgs.coreutils pkgs.gnused];
    serviceConfig.Type = "oneshot";
    script = ''
      alerts=$(df --output=pcent,avail,target -h / /workspace | tail -n +2 |
        while read -r pcent avail target; do
          if [ "''${pcent%\%}" -ge 90 ]; then
            echo "$target is $pcent full ($avail free)"
          fi
        done)
      if [ -n "$alerts" ]; then
        printf '%s\n' "$alerts" > /run/disk-alert
        printf '%s\n' "$alerts" | sed 's/^/<4>/'
      else
        rm -f /run/disk-alert
      fi
    '';
  };
  systemd.timers.disk-alert = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "15min";
    };
  };
  environment.interactiveShellInit = ''
    if [ -s /run/disk-alert ]; then
      printf '\033[1;31mDisk alert:\033[0m %s\n' "$(cat /run/disk-alert)"
    fi
  '';

  # T3 Code's SSH backend runs its downloaded generic-Linux release binary.
  programs.nix-ld.enable = true;
  # T3 Code's preview browser, a downloaded chrome-headless-shell.
  programs.nix-ld.libraries = with pkgs; [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    dbus
    expat
    glib
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    systemd
  ];

  # nh - nix helper for better CLI experience
  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 7d --keep 3";
    flake = "/home/${username}/nixos-config";
  };

  programs.zsh.enable = true;
  environment.systemPackages = [pkgs.git];
  # SSH clients such as Ghostty need their terminfo for correct line editing.
  environment.enableAllTerminfo = true;

  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    accept-flake-config = true;
    trusted-users = ["root" username];
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
  };

  system.stateVersion = "26.05";
}
