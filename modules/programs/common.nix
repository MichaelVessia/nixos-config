{
  lib,
  config,
  pkgs,
  pkgs-unstable,
  inputs,
  ...
}: {
  # Packages that should be installed to the user profile.
  home.packages = with pkgs;
    [
      fastfetch

      # archives
      zip
      xz
      unzip
      p7zip

      # utils
      bun
      nodejs # needed by T3 Antigravity ACP runtime and agent tooling
      python3 # needed for claude-code plugins (hookify)
      ripgrep # recursively searches directories for a regex pattern
      ast-grep # structural search and replace
      jq # A lightweight and flexible command-line JSON processor
      yq-go # yaml processor https://github.com/mikefarah/yq
      fd # find replacement
      ncdu # disk usage
      curl
      wget
      pkgs-unstable.gws # Google Workspace CLI; only in unstable
      (pkgs.callPackage ./linear-cli {}) # Linear CLI
      lefthook
      # Note: atuin, zoxide, fzf, eza, and bat are configured as programs in shell.nix for shell integration

      # networking tools
      dnsutils # `dig` + `nslookup`
      cloudflared # Cloudflare tunnels; `cloudflared tunnel --url http://localhost:PORT` for a quick public URL

      # misc
      file
      which
      tree
      gnused
      gnutar
      gawk
      zstd
      gnupg

      # nix related
      #
      # it provides the command `nom` works just like `nix`
      # with more details log output
      nix-output-monitor
      nh # nix helper - better CLI for nixos-rebuild/darwin-rebuild
      pkgs-unstable.devbox # portable development environments; repos pin devbox.lock to newer releases than stable ships

      # productivity
      obsidian # note-taking and knowledge management

      # terminal emulators
      tmux # DMS uses it as its terminal multiplexer

      btop # replacement of htop/nmon
      difftastic # structural git diff viewer
      lazydocker # terminal UI for docker
      lsof # list open files

      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.agent-browser
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      pngpaste # grab images from clipboard
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      pkgs-unstable.signal-desktop # Signal expires old builds; keep it on the rolling package set.
      wl-clipboard # clipboard provider for wayland (required for neovim clipboard integration)
      xclip # X11 clipboard provider
      iotop # io monitoring
      iftop # network monitoring
      strace # system call monitoring
      ltrace # library call monitoring
      sysstat
      lm_sensors # for `sensors` command
      ethtool
      pciutils # lspci
      usbutils # lsusb
    ];
}
