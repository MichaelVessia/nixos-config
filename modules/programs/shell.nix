{
  config,
  pkgs,
  lib,
  ...
}: let
  direnvPackage =
    if pkgs.stdenv.hostPlatform.isDarwin
    then
      pkgs.direnv.overrideAttrs (_: {
        # nixpkgs' shell checks are killed in the Darwin sandbox (Fish since
        # 2.37.1, Bash "aliases" since 2.38.2). Run only the Go tests.
        checkPhase = ''
          runHook preCheck
          make test-go
          runHook postCheck
        '';
      })
    else pkgs.direnv;
in {
  # starship - an customizable prompt for any shell
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    # custom settings
    settings = {
      add_newline = false;
      aws.disabled = true;
      gcloud.disabled = true;
      # line_break.disabled = true;  # causes line-wrap issues with long prompts
      package.disabled = true;
    };
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    initContent = ''
      export PATH="/opt/homebrew/bin:$PATH:$HOME/bin:$HOME/.local/bin:$HOME/.bun/bin"
      export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"

      # fzf settings - use fd for faster file search
      export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border"
      export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
      export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
      export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'

      # sops-nix secrets (platform-aware: NixOS uses /run/secrets/, macOS uses ~/.config/sops-nix/secrets/)
      SECRETS_DIR="/run/secrets"
      [ -d "$HOME/.config/sops-nix/secrets" ] && SECRETS_DIR="$HOME/.config/sops-nix/secrets"

      [ -f "$SECRETS_DIR/flocasts_npm_token" ] && export FLOCASTS_NPM_TOKEN="$(<"$SECRETS_DIR/flocasts_npm_token")"
      [ -f "$SECRETS_DIR/github_token" ] && export GITHUB_TOKEN="$(<"$SECRETS_DIR/github_token")"
      [ -f "$SECRETS_DIR/typesafe_api_key" ] && export TYPESAFE_API_KEY="$(<"$SECRETS_DIR/typesafe_api_key")"
      # dev-machine cannot read nixos-secrets, so its key is a local 0600 file.
      [ -z "''${TYPESAFE_API_KEY:-}" ] && [ -f "$HOME/.config/typesafe/api_key" ] && export TYPESAFE_API_KEY="$(<"$HOME/.config/typesafe/api_key")"
    '';

    shellAliases = {
      vim = "nvim";

      # AI tools
      c = "claude";
      cr = "claude --resume";
      cy = "claude --dangerously-skip-permissions";
      cry = "claude --resume --dangerously-skip-permissions";
      co = "codex";
      coy = "codex --yolo";
      cory = "codex --resume --yolo";

      # eza aliases (ls replacement)
      ls = "eza";
      ll = "eza -l";
      la = "eza -la";
      lt = "eza --tree";

      # zoxide aliases (cd replacement)
      cd = "z";
      cdls = "zoxide query --list | fzf --header 'Choose directory'";

      # bat aliases (cat replacement)
      cat = "bat";

      # Verbosity and qol
      cp = "cp -v";
      ddf = "df -h";
      mkdir = "mkdir -p";
      mv = "mv -v";
      rm = "rm -v";
    };

    sessionVariables =
      {
        EDITOR = "nvim";
        VISUAL = "nvim";
        NIXOS_CONFIG = "$HOME/nixos-config";
        TMPDIR = "$HOME/.cache/tmp";
        NH_FLAKE = "$HOME/nixos-config"; # for nh on all platforms
      }
      // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        # agent-browser launches Brave instead of its bundled Chromium, so
        # AI-agent browser automation (Claude Code, Codex, ...) uses the same
        # browser the human runs. Login state still needs either a one-time
        # `agent-browser open <url> --headed` login (persisted state) or
        # attaching to a running Brave via --cdp.
        AGENT_BROWSER_EXECUTABLE_PATH = "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser";
      };
  };

  # atuin - magical shell history
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      auto_sync = true;
      sync_frequency = "5m";
      search_mode = "fuzzy";
    };
  };

  # zoxide - smarter cd command
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  # fzf - fuzzy finder
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  # eza - modern ls replacement
  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    git = true;
    icons = "auto";
  };

  # bat - cat replacement with syntax highlighting
  programs.bat = {
    enable = true;
  };

  # direnv - load/unload environment based on directory
  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    package = direnvPackage;
    nix-direnv.enable = true;
    # Each T3 worktree is a new path, so allow its .envrc without `direnv allow`.
    # direnv matches resolved paths, and dev-machine links ~/.t3/worktrees to
    # /workspace/<user>/t3-worktrees.
    config.whitelist.prefix = [
      "${config.home.homeDirectory}/.t3/worktrees"
      "/workspace/${config.home.username}/t3-worktrees"
      "/workspace/${config.home.username}/projects"
    ];
  };

  # Tools such as nix develop, bun, and Vitest leave data in TMPDIR, so remove
  # entries after 3 days.
  systemd.user.tmpfiles.rules = lib.mkIf pkgs.stdenv.hostPlatform.isLinux [
    "d %h/.cache/tmp 0700 - - 3d"
  ];
  # Cleanup is best effort. A file it cannot remove (read-only or root-owned)
  # exits CANTCREAT, and a failed user unit makes NixOS activation roll back.
  xdg.configFile."systemd/user/systemd-tmpfiles-clean.service.d/best-effort.conf" = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    text = ''
      [Service]
      SuccessExitStatus=DATAERR CANTCREAT
    '';
  };
  launchd.agents.clean-tmpdir = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "/usr/bin/find"
        "${config.home.homeDirectory}/.cache/tmp"
        "-mindepth"
        "1"
        "-mtime"
        "+3"
        "-delete"
      ];
      StartCalendarInterval = [
        {
          Hour = 4;
          Minute = 0;
        }
      ];
    };
  };
}
