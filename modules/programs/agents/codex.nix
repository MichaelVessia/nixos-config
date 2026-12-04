# When the CLIProxyAPI hub is enabled, Codex routes requests through the hub
# and configures work MCP servers (Figma, FloSports Executor).
#
# On personal hosts (cliproxyHub.enable = false), Codex authenticates directly
# to OpenAI (`codex login`), skips the hub provider and work MCP servers,
# and keeps only personal MCP entries (Executor).
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  codexUnwrapped = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex;

  # Codex starts a shared background server by default, which requires a
  # packaged install (codex-package.json) that the Nix package does not ship.
  codexPkg = pkgs.symlinkJoin {
    name = "codex-wrapped-${codexUnwrapped.version or "0"}";
    paths = [codexUnwrapped];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/codex --add-flags --no-daemon
    '';
  };
  sharedInstructions = builtins.readFile ./shared/instructions.md;
  hub = config.agentHarnesses.cliproxyHub;

  codexConfig =
    {
      personality = "pragmatic";
      model = "gpt-6.2-sol";
      model_reasoning_effort = "medium";
      features.goals = true;
      marketplaces.t3-pstack = {
        source_type = "local";
        source = "${config.home.homeDirectory}/.local/share/t3-pstack/source";
      };
      plugins."t3-pstack@t3-pstack".enabled = true;
      # Agent shells exit, but the Nx daemon detaches and outlives them.
      shell_environment_policy.set.NX_DAEMON = "false";
      tui = {
        status_line = ["model-with-reasoning" "current-dir" "git-branch" "context-used"];
      };
      mcp_servers =
        lib.optionalAttrs hub.enable {
          figma.url = config.agentHarnesses.figma.url;
          executor-flosports.url = config.agentHarnesses.executorFlosports.url;
        }
        // lib.optionalAttrs config.agentHarnesses.executor.enable {
          executor = {
            command = lib.getExe config.agentHarnesses.executor.package;
            args = ["mcp" "--host" config.agentHarnesses.executor.origin];
            disabled_tools = ["resume"];
          };
        };
    }
    // lib.optionalAttrs hub.enable {
      model_provider = "cliproxy";
      model_providers.cliproxy = {
        name = "CLIProxyAPI";
        base_url = "${hub.url}/v1";
        wire_api = "responses";
        requires_openai_auth = false;
        supports_websockets = true;
        auth = {
          command = "${pkgs.coreutils}/bin/cat";
          args = [hub.keyFile];
        };
      };
    };

  codexConfigFile = (pkgs.formats.toml {}).generate "codex-config.toml" codexConfig;
in {
  options.agentHarnesses.codex.package = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    description = "Wrapped Codex CLI package.";
  };

  config = {
    agentHarnesses.codex.package = codexPkg;
    home.packages = [codexPkg];

    home.file.".codex/AGENTS.md".text = sharedInstructions;

    home.activation = {
      codexConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
        install -Dm644 ${codexConfigFile} "$HOME/.codex/config.toml"
      '';
    };
  };
}
