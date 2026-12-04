{
  lib,
  pkgs,
  pkgs-unstable,
  inputs,
  ...
}: {
  imports = [
    ../common.nix
    ../../modules/programs/agents/options.nix
    ../../modules/programs/agents/shared.nix
    ../../modules/programs/agents/claude-code
    ../../modules/programs/agents/codex.nix
    ../../modules/programs/agents/grok.nix
    ../../modules/programs/gcloud.nix
    ../../modules/programs/git.nix
    ../../modules/programs/shell.nix
    ../../modules/programs/ssh.nix
    ../../modules/programs/vaults.nix
  ];

  scripts.groups = ["git"];

  # dev-machine has no sops key. Copy the hub client key here by hand.
  agentHarnesses.cliproxyHub.keyFile = "/home/michaelvessia/.config/cliproxyapi/access-key";

  agentSkills.personal = [
    "agent-browser"
    "effect-program-design"
    "leaving-pr-comments"
    "pstack-sync"
  ];

  vaults.profile = "work";

  # shell.nix defaults to nvim, which comes from nvf. NixOS installs nano.
  home.sessionVariables = {
    EDITOR = lib.mkForce "nano";
    VISUAL = lib.mkForce "nano";
    # Agent installs fill these, so keep them on the workspace volume with
    # the clones instead of the root volume.
    BUN_INSTALL_CACHE_DIR = "/workspace/michaelvessia/cache/bun";
    npm_config_cache = "/workspace/michaelvessia/cache/npm";
    # agent-browser does not search PATH for Chrome, and its downloaded
    # Chrome does not run on NixOS.
    AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe pkgs.chromium;
  };
  # Agent builds fill TMPDIR too. shell.nix sets it in zsh's variables, which
  # load after home.sessionVariables. Keep shell.nix's 3-day cleanup.
  programs.zsh.sessionVariables.TMPDIR = lib.mkForce "/workspace/michaelvessia/tmp";
  systemd.user.tmpfiles.rules = ["d /workspace/michaelvessia/tmp 0700 - - 3d"];

  home.username = "michaelvessia";
  home.homeDirectory = "/home/michaelvessia";

  home.packages = with pkgs; [
    ripgrep
    fd
    jq
    curl
    btop
    difftastic
    python3
    awscli2
    pkgs-unstable.devbox # repos pin devbox.lock to newer releases than stable ships
    (pkgs-unstable.callPackage ../../modules/programs/pup {}) # Datadog API CLI; needs newer rustc than 25.11 ships
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.agent-browser
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
  ];
}
