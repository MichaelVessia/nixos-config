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
    ./hardware-configuration.nix
    ../../modules/ssh-server.nix
    ../../modules/homelab-ca/nixos.nix
    ../../modules/host-metrics.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Keep the Intel Alder Lake-N HDMI HDA codec and Bluetooth USB radio awake;
  # default power_save=10 wedges HDMI PCM clocks on TV wake and btusb
  # autosuspend adds controller wake jitter.
  boot.extraModprobeConfig = ''
    options snd_hda_intel power_save=0 power_save_controller=N
    options btusb enable_autosuspend=0
  '';
  powerManagement.cpuFreqGovernor = "performance";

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
    wireplumber = {
      enable = true;
      extraConfig."50-hdmi-audio" = {
        "monitor.alsa.rules" = [
          {
            matches = [{"device.name" = "alsa_card.pci-0000_00_1f.3";}];
            actions.update-props = {
              "api.acp.auto-profile" = false;
              "device.profile" = "output:hdmi-stereo";
            };
          }
          {
            matches = [{"node.name" = "~alsa_output\\.pci-0000_00_1f\\.3\\.hdmi-.*";}];
            actions.update-props = {
              "session.suspend-timeout-seconds" = 0;
              "node.pause-on-idle" = false;
            };
          }
        ];
      };
    };
  };

  # Re-initialize the HDMI audio profile when the TV powers back on or switches
  # inputs; otherwise an existing PipeWire/Moonlight stream can xrun after the
  # HDMI clock renegotiates.
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="drm", ENV{HOTPLUG}=="1", TAG+="systemd", ENV{SYSTEMD_WANTS}+="arcade-hdmi-audio-reset.service"
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="8087", ATTR{idProduct}=="0026", ATTR{power/control}="on"
  '';
  systemd.services.arcade-hdmi-audio-reset = {
    description = "Reset HDMI audio profile after TV hotplug";
    path = [pkgs.pipewire pkgs.wireplumber pkgs.jq pkgs.gnugrep];
    serviceConfig = {
      Type = "oneshot";
      User = username;
      Environment = [
        "XDG_RUNTIME_DIR=/run/user/1000"
        "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
      ];
    };
    script = ''
      sleep 2
      grep -q '^connected$' /sys/class/drm/card*-HDMI-*/status 2>/dev/null || exit 0
      card_id=$(pw-dump 2>/dev/null | jq -r '.[] | select(.info.props?["device.name"]? == "alsa_card.pci-0000_00_1f.3") | .id' | head -n1 || true)
      [ -n "$card_id" ] || exit 0
      profiles=$(pw-dump "$card_id" 2>/dev/null || true)
      off_idx=$(printf '%s\n' "$profiles" | jq -r '.[0].info.params.EnumProfile[]? | select(.name == "off") | .index' | head -n1 || true)
      hdmi_idx=$(printf '%s\n' "$profiles" | jq -r '.[0].info.params.EnumProfile[]? | select((.name | test("^output:hdmi-stereo(-extra[0-9]+)?$")) and .available == "yes") | .index' | head -n1 || true)
      [ -n "$hdmi_idx" ] || exit 0
      wpctl set-profile "$card_id" "''${off_idx:-0}"
      sleep 0.5
      wpctl set-profile "$card_id" "$hdmi_idx"
      sleep 0.5
      wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 || true
      wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.0 || true
    '';
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        FastConnectable = true;
        JustWorksRepairing = "always";
      };
      LE = {
        MinConnectionInterval = 6;
        MaxConnectionInterval = 6;
        ConnectionLatency = 0;
      };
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
  systemd.services."getty@tty1".enable = false;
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
