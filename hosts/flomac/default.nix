{
  config,
  lib,
  pkgs,
  username,
  ...
}: let
  homelabCa = ../../modules/homelab-ca/caddy-local-root.crt;
  sshKeys = import ../../modules/ssh-keys.nix;
in {
  # System-level nix-darwin configuration
  # Manages Homebrew and macOS system settings
  imports = [
    ../../modules/host-metrics-darwin.nix
  ];

  fonts.packages = [
    pkgs.nerd-fonts.jetbrains-mono
  ];

  # Enable Homebrew management through nix-darwin
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      # Homebrew no longer supports the bundle install --cleanup switch.
      cleanup = "none";
    };

    # Third-party taps
    taps = [
      "anomalyco/tap" # Hex
      "humanlayer/humanlayer"
      "nkzw-tech/tap" # codiff
      "stablyai/orca"
    ];

    # CLI tools that work better from Homebrew
    brews = [
      "mas" # Mac App Store CLI
      "mosh"
    ];

    # GUI Applications (casks)
    casks = [
      "1password"
      "aws-vpn-client"
      "brave-browser"
      "chatgpt"
      "claude" # Desktop app; llm-agents claude-desktop is currently Linux-only
      "cmux"
      "nkzw-tech/tap/codiff"
      "codex-app"
      "cursor"
      "figma"
      "ghostty"
      "hammerspoon"
      "google-drive"
      "grok-bot"
      "anomalyco/tap/hex"
      "humanlayer/humanlayer/humanlayer"
      "jordanbaird-ice"
      "karabiner-elements"
      "linear"
      "openlens"
      "orbstack"
      "protonvpn"
      "raycast"
      "shottr"
      "stablyai/orca/orca"
      "t3-code" # Minimal GUI for orchestrating AI coding agents (t3.codes)
      "t3-code@nightly"
      "tailscale-app"
      "libreoffice"
      "zed"
      "zoom"
    ];

    # Mac App Store apps (requires mas)
    # Slack and Okta Verify are MDM-managed but registered with the App Store,
    # so they must be listed here or `--cleanup` tries (and fails) to
    # uninstall the root-owned app bundles.
    masApps = {
      # "Xcode" = 497799835; # Too large, install manually if needed
      "Amphetamine" = 937984704;
      "Okta Verify" = 490179405;
      "Slack" = 803453959;
    };

    # MDM handles Slack/Okta Verify updates and mas can't (VPP apps aren't in
    # the user's purchase history, so `mas upgrade` fails with "No downloads
    # initiated"). Skip their install/upgrade; cleanup still sees the masApps
    # entries above and keeps them. The Brewfile is evaluated as Ruby, so this
    # sets the skip list for the same `brew bundle` run.
    extraConfig = ''
      ENV["HOMEBREW_BUNDLE_MAS_SKIP"] = "490179405 803453959"
    '';
  };

  # System configuration
  system = {
    # Activation runs as root, where brew is neither on PATH nor willing to
    # run; invoke it the same way the homebrew module does.
    activationScripts.extraActivation.text = ''
      if [ -x /opt/homebrew/bin/brew ]; then
        sudo --user=${username} --set-home /opt/homebrew/bin/brew trust --tap anomalyco/tap >/dev/null
        sudo --user=${username} --set-home /opt/homebrew/bin/brew trust --tap humanlayer/humanlayer >/dev/null
        sudo --user=${username} --set-home /opt/homebrew/bin/brew trust --tap nkzw-tech/tap >/dev/null
        sudo --user=${username} --set-home /opt/homebrew/bin/brew trust --tap stablyai/orca >/dev/null
      fi

      # Remove the retired P-256 Caddy Local Authority root CA if still present.
      /usr/bin/security delete-certificate -Z BE1AE9DFCB229622040B95A2F8917E4F2C92D57A \
        /Library/Keychains/System.keychain >/dev/null 2>&1 || true

      # Trust the homelab Caddy CA for internal HTTPS services such as Maple.
      if ! /usr/bin/security verify-cert -c ${homelabCa} >/dev/null 2>&1; then
        /usr/bin/security add-trusted-cert -d -r trustRoot \
          -k /Library/Keychains/System.keychain ${homelabCa} ||
          echo "warning: could not trust the homelab Caddy CA" >&2
      fi
    '';

    stateVersion = 5;
    primaryUser = username;
    defaults = {
      # Dock settings
      dock = {
        autohide = true;
        orientation = "bottom";
        show-recents = false;
        tilesize = 48;
      };

      # Finder settings
      finder = {
        AppleShowAllExtensions = true;
        FXEnableExtensionChangeWarning = false;
        QuitMenuItem = true;
        ShowPathbar = true;
        ShowStatusBar = true;
      };

      # Global macOS settings
      NSGlobalDomain = {
        AppleInterfaceStyle = "Dark";
        AppleShowAllExtensions = true;
        ApplePressAndHoldEnabled = false; # Disable accent popup on key hold
        InitialKeyRepeat = 15;
        KeyRepeat = 2;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;
      };

      # Mission Control / Spaces settings
      CustomUserPreferences = {
        # Keep Brave as the default browser without repeated Chrome prompts.
        "com.google.Chrome".DefaultBrowserSettingEnabled = false;
        # Start Tailscale at login so MagicDNS works after a reboot.
        "io.tailscale.ipn.macsys".TailscaleStartOnLogin = true;
        "com.apple.dock" = {
          mru-spaces = false; # Don't auto-rearrange Spaces
        };
        "com.apple.spaces" = {
          spans-displays = true; # All monitors switch together (like Plasma)
        };
        # Enable Cmd+1-8 for Mission Control desktop switching
        "com.apple.symbolichotkeys" = {
          AppleSymbolicHotKeys = {
            # Disable Spotlight shortcut (Cmd+Space) - use Raycast instead
            "64" = {enabled = false;};
            # Disable screenshot shortcuts (conflict with move-to-desktop)
            "28" = {enabled = false;}; # Cmd+Shift+3
            "30" = {enabled = false;}; # Cmd+Shift+4
            "184" = {enabled = false;}; # Cmd+Shift+5
            # Switch to Desktop 1-8 (IDs 118-125), modifier 1048576 = Cmd
            "118" = {
              enabled = true;
              value = {
                parameters = [49 18 1048576];
                type = "standard";
              };
            };
            "119" = {
              enabled = true;
              value = {
                parameters = [50 19 1048576];
                type = "standard";
              };
            };
            "120" = {
              enabled = true;
              value = {
                parameters = [51 20 1048576];
                type = "standard";
              };
            };
            "121" = {
              enabled = true;
              value = {
                parameters = [52 21 1048576];
                type = "standard";
              };
            };
            "122" = {
              enabled = true;
              value = {
                parameters = [53 23 1048576];
                type = "standard";
              };
            };
            "123" = {
              enabled = true;
              value = {
                parameters = [54 22 1048576];
                type = "standard";
              };
            };
            "124" = {
              enabled = true;
              value = {
                parameters = [55 26 1048576];
                type = "standard";
              };
            };
            "125" = {
              enabled = true;
              value = {
                parameters = [56 28 1048576];
                type = "standard";
              };
            };
            # Move window to space: handled by Hammerspoon (Cmd+Shift+1-8)
          };
        };
      };
    };
  };

  # Nix configuration
  # Using Determinate Nix, so disable nix-darwin's Nix management
  nix.enable = false;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Set up user
  users.users.${username} = {
    name = username;
    home = "/Users/${username}";
    openssh.authorizedKeys.keys =
      sshKeys.foundry.darwin
      ++ sshKeys.forge.darwin
      ++ sshKeys.devMachine.darwin;
  };

  # Set macOS hostname. IT MDM manages ComputerName and LocalHostName.
  networking.hostName = "flomac";

  # Tailscale MagicDNS is the default resolver and does not know .lan names.
  environment.etc."resolver/lan".text = ''
    nameserver 192.168.1.200
  '';

  # Reach the work apps through Hearth's tailnet endpoint, as Foundry does. Public DNS
  # gives their LAN address, which flomac cannot reach. nix-darwin has no
  # networking.hosts, so activation keeps one marked line in /etc/hosts.
  system.activationScripts.postActivation.text = let
    marker = "# nixos-config: hearth work endpoint";
    names = lib.concatStringsSep " " [
      "home.vessia.net"
      "homepage.home.vessia.net"
      "maple.home.vessia.net"
      "login.home.vessia.net"
      "notes.home.vessia.net"
      "auth.home.vessia.net"
    ];
  in ''
    /usr/bin/sed -i "" '/${marker}$/d' /etc/hosts
    echo "100.97.48.31 ${names} ${marker}" >> /etc/hosts
    /usr/bin/dscacheutil -flushcache
    /usr/bin/killall -HUP mDNSResponder || true
  '';

  # Environment variables
  environment.systemPackages = with pkgs; [
    _1password-cli
    (callPackage ./namespace-devbox.nix {})
    coreutils # provides gtimeout, gdate, etc.
    openssh # OpenSSH 10.6 for outbound ssh-mldsa44-ed25519 keys
    vim
  ];
}
