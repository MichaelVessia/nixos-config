{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  # Wrapped scripts with explicit deps
  claude-statusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [pkgs.jq pkgs.git pkgs.coreutils];
    text = ''
      input=$(cat)

      cwd=$(echo "$input" | jq -r '.workspace.current_dir')
      model=$(echo "$input" | jq -r '.model.display_name')
      output_style=$(echo "$input" | jq -r '.output_style.name // "default"')
      current_dir=$(basename "$cwd")

      # Git: green  for clean, yellow  for dirty
      git_info=""
      if git -C "$cwd" --no-optional-locks rev-parse --git-dir > /dev/null 2>&1; then
        branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
        if [[ -n $(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null) ]]; then
          git_info=$(printf "\033[33m  %s\033[0m" "$branch")
        else
          git_info=$(printf "\033[32m  %s\033[0m" "$branch")
        fi
      fi

      # Context: green < 50%, yellow < 75%, red >= 75%
      context_info=""
      usage=$(echo "$input" | jq '.context_window.current_usage')
      if [ "$usage" != "null" ]; then
        current=$(echo "$usage" | jq '.input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens')
        size=$(echo "$usage" | jq '.context_window.context_window_size')
        pct=$((current * 100 / size))
        if [ "$pct" -lt 50 ]; then
          color="\033[32m"
        elif [ "$pct" -lt 75 ]; then
          color="\033[33m"
        else
          color="\033[31m"
        fi
        context_info=$(printf " \033[2m|\033[0m ''${color}%d%%\033[0m ctx" "$pct")
      fi

      hostname=$(hostname -s)

      # Output style (only if not default)
      style_info=""
      if [ "$output_style" != "default" ]; then
        style_info=$(printf " \033[2m|\033[0m \033[36m%s\033[0m" "$output_style")
      fi

      printf "\033[32m%s\033[0m@\033[34m%s\033[0m in \033[36m%s\033[0m%s \033[2m|\033[0m \033[35m%s\033[0m%s%s" \
        "$USER" "$hostname" "$current_dir" "''${git_info:+ $git_info}" "$model" "$style_info" "$context_info"
    '';
  };

  # SessionStart hook: agent Bash shells skip the zsh direnv hook and ~/.zshrc,
  # so load the project's allowed .envrc (devbox node/pnpm) and the npm token
  # into CLAUDE_ENV_FILE. direnv exports nothing for a blocked .envrc.
  # The hook runs again on each resume, so it replaces its own marked block.
  # Appending grew the file past the 128 KB argument limit for Bash commands.
  claude-direnv-env = pkgs.writeShellApplication {
    name = "claude-direnv-env";
    runtimeInputs = [config.programs.direnv.package pkgs.coreutils pkgs.gnused];
    text = ''
      [ -n "''${CLAUDE_ENV_FILE:-}" ] || exit 0
      begin="# >>> claude-direnv-env"
      end="# <<< claude-direnv-env"
      tmp="$(mktemp "$CLAUDE_ENV_FILE.XXXXXX")"
      trap 'rm -f "$tmp"' EXIT
      if [ -f "$CLAUDE_ENV_FILE" ]; then
        sed "/^$begin\$/,/^$end\$/d" "$CLAUDE_ENV_FILE" > "$tmp"
      fi
      secrets_dir="/run/secrets"
      [ -d "$HOME/.config/sops-nix/secrets" ] && secrets_dir="$HOME/.config/sops-nix/secrets"
      {
        echo "$begin"
        if [ -r "$secrets_dir/flocasts_npm_token" ]; then
          echo "export FLOCASTS_NPM_TOKEN=\"\$(cat '$secrets_dir/flocasts_npm_token')\""
        fi
        cd "''${CLAUDE_PROJECT_DIR:-$PWD}"
        direnv export bash 2>/dev/null || true
        echo "$end"
      } >> "$tmp"
      mv "$tmp" "$CLAUDE_ENV_FILE"
    '';
  };

  sharedInstructions = builtins.readFile ../shared/instructions.md;

  mcpServersFile = (pkgs.formats.json {}).generate "claude-mcp-servers.json" (
    {
      figma = {
        type = "http";
        url = config.agentHarnesses.figma.url;
      };
      executor-flosports = {
        type = "http";
        url = config.agentHarnesses.executorFlosports.url;
      };
    }
    // lib.optionalAttrs config.agentHarnesses.executor.enable {
      executor = {
        type = "http";
        url = config.agentHarnesses.executor.url;
      };
    }
  );

  # Settings as Nix attrset
  settings = {
    "$schema" = "https://json.schemastore.org/claude-code-settings.json";
    theme = "auto";
    model = "opus";
    effortLevel = "high";
    attribution = {
      commit = "";
      pr = "";
    };
    teammateMode = "in-process";
    autoMemoryEnabled = false;
    env = {
      CLAUDE_CODE_CERT_STORE = "bundled,system";
      CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS = "1";
      # Agent shells exit, but the Nx daemon detaches and outlives them.
      NX_DAEMON = "false";
    };
    disableClaudeAiConnectors = true;
    skipDangerousModePermissionPrompt = true;
    enabledPlugins = {
      "t3-pstack@t3-pstack" = true;
      # floai's SessionStart hook asks every session to install the flo CLI, which this setup does not use.
      "floai@synced" = false;
      "floai@flocasts" = false;
    };
    statusLine = {
      type = "command";
      command = "claude-statusline";
    };
    hooks = {
      SessionStart = [
        {
          hooks = [
            {
              type = "command";
              command = "claude-direnv-env";
              # The devbox init hook runs pnpm install.
              timeout = 300;
            }
          ];
        }
      ];
    };
    permissions = {
      deny = [
        "Bash(rm -rf /)"
        "Bash(rm -rf /*)"
        "Bash(rm -rf ~)"
        "Bash(rm -rf $HOME)"
        "Bash(rm -rf ~/*)"
        "Bash(rm -rf $HOME/*)"
        "Bash(mkfs:*)"
        "Bash(dd if=/dev/zero:*)"
        "Bash(dd if=/dev/urandom:*)"
        "Bash(dd of=/dev/sd:*)"
        "Bash(dd of=/dev/nvme:*)"
        "Bash(chmod -R 777 /)"
        "Bash(chmod -R 777 /*)"
        "Bash(git push --force origin main)"
        "Bash(git push --force origin master)"
        "Bash(git push -f origin main)"
        "Bash(git push -f origin master)"
        "mcp__executor__resume"
      ];
      allow = [
        "Bash(git:*)"
        "Bash(gh:*)"
        "Bash(nix search:*)"
        "Bash(nix show:*)"
        "Bash(nix build:*)"
        "Bash(nix develop:*)"
        "Bash(nix shell:*)"
        "Bash(nix run:*)"
        "Bash(nix flake:*)"
        "Bash(nix eval:*)"
        "Bash(nix repl:*)"
        "Bash(nix why-depends:*)"
        "Bash(nix path-info:*)"
        "Bash(nix derivation show:*)"
        "Bash(nix hash:*)"
        "Bash(nix log:*)"
        "Bash(nix copy:*)"
        "Bash(nix profile list:*)"
        "Bash(nix profile history:*)"
        "Bash(nix-build:*)"
        "Bash(nix-shell:*)"
        "Bash(nix-prefetch-url:*)"
        "Bash(nix-prefetch-git:*)"
        "Bash(nix-instantiate:*)"
        "Bash(nix-store --query:*)"
        "Bash(nix-store -q:*)"
        "Bash(nix-env -q:*)"
        "Bash(nix-env --query:*)"
        "Bash(nix-channel --list:*)"
        "Bash(nh os build:*)"
        "Bash(nh os test:*)"
        "Bash(nh os boot:*)"
        "Bash(nh home:*)"
        "Bash(nh search:*)"
        "Bash(curl:*)"
        "Bash(ls:*)"
        "Bash(cat:*)"
        "Bash(head:*)"
        "Bash(tail:*)"
        "Bash(find:*)"
        "Bash(fd:*)"
        "Bash(file:*)"
        "Bash(readlink:*)"
        "Bash(realpath:*)"
        "Bash(tar:*)"
        "Bash(unzip:*)"
        "Bash(gzip:*)"
        "Bash(gunzip:*)"
        "Bash(timeout:*)"
        "Bash(mkdir:*)"
        "Bash(cp:*)"
        "Bash(mv:*)"
        "Bash(rm:*)"
        "Bash(grep:*)"
        "Bash(rg:*)"
        "Bash(sed:*)"
        "Bash(awk:*)"
        "Bash(jq:*)"
        "Bash(which:*)"
        "Bash(whereis:*)"
        "Bash(type:*)"
        "Bash(echo:*)"
        "Bash(printf:*)"
        "Bash(pwd)"
        "Bash(env)"
        "Bash(printenv:*)"
        "Bash(date:*)"
        "Bash(wc:*)"
        "Bash(sort:*)"
        "Bash(uniq:*)"
        "Bash(cut:*)"
        "Bash(tr:*)"
        "Bash(diff:*)"
        "Bash(comm:*)"
        "Bash(tee:*)"
        "Bash(xargs:*)"
        "Bash(npm:*)"
        "Bash(npx:*)"
        "Bash(pnpm:*)"
        "Bash(yarn:*)"
        "Bash(bun:*)"
        "Bash(node:*)"
        "Bash(tsc:*)"
        "Bash(tsx:*)"
        "Bash(python:*)"
        "Bash(python3:*)"
        "Bash(pip:*)"
        "Bash(pip3:*)"
        "Bash(cargo:*)"
        "Bash(rustc:*)"
        "Bash(go:*)"
        "Bash(make:*)"
        "Bash(docker:*)"
        "Bash(strings:*)"
        "Bash(stat:*)"
        "Bash(du:*)"
        "Bash(df:*)"
        "Bash(tree:*)"
        "Bash(bat:*)"
        "Bash(less:*)"
        "Bash(man:*)"
        "WebSearch"
        "WebFetch(domain:*)"
        "Read(**)"
      ];
    };
  };

  # Claude sends requests through the CLIProxyAPI hub with the hub's client
  # key instead of a Claude login.
  hub = config.agentHarnesses.cliproxyHub;
  claudeSettingsFile = pkgs.writeText "claude-settings.json" (builtins.toJSON (
    lib.recursiveUpdate settings {
      env.ANTHROPIC_BASE_URL = hub.url;
      apiKeyHelper = "${pkgs.coreutils}/bin/cat ${lib.escapeShellArg hub.keyFile}";
    }
  ));
in {
  config = {
    agentHarnesses.claude.enable = true;

    home.file.".claude/CLAUDE.md".text = sharedInstructions;

    # Copy Claude config as a regular file (not symlink)
    home.activation.claudeConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
      rm -f "$HOME/.claude/settings.json"
      install -Dm644 ${claudeSettingsFile} "$HOME/.claude/settings.json"
    '';

    # Claude stores user- and project-scoped MCP configuration alongside
    # mutable runtime state in ~/.claude.json. Centralize MCP servers at user
    # scope and clear project servers while preserving all other state.
    home.activation.claudeMcpConfig = lib.hm.dag.entryAfter ["claudeConfig"] ''
      config_file="$HOME/.claude.json"
      temporary_file="$(${pkgs.coreutils}/bin/mktemp)"

      if [ -f "$config_file" ]; then
        ${pkgs.jq}/bin/jq --slurpfile mcpServers ${mcpServersFile} '
          .mcpServers = $mcpServers[0]
          | if (.projects | type) == "object"
            then .projects |= with_entries(
              .value |= if type == "object" then .mcpServers = {} else . end
            )
            else .
            end
        ' "$config_file" > "$temporary_file"
      else
        ${pkgs.jq}/bin/jq --slurpfile mcpServers ${mcpServersFile} \
          -n '{mcpServers: $mcpServers[0]}' > "$temporary_file"
      fi

      $DRY_RUN_CMD install -Dm600 "$temporary_file" "$config_file"
      rm -f "$temporary_file"
    '';

    # Claude CLI + helper binaries in PATH for hooks and manual use
    home.packages = [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
      claude-statusline
      claude-direnv-env
      pkgs.nodejs
    ];
  };
}
