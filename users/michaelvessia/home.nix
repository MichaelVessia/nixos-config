{
  config,
  pkgs,
  pkgs-unstable,
  inputs,
  ...
}: {
  imports = [
    ../common.nix
    ../../modules/programs
    ../../modules/programs/agents/options.nix
    ../../modules/programs/agents/shared.nix
    ../../modules/programs/agents/codex.nix
    ../../modules/programs/agents/grok.nix
    ../../modules/programs/niri.nix
    ../../modules/programs/hex
    ../../modules/programs/hemoglowbin.nix
  ];

  home.packages = [
    (pkgs.callPackage ../../modules/programs/agents/executor-package.nix {})
    inputs.grok-bot.packages.${pkgs.stdenv.hostPlatform.system}.default
    (pkgs.callPackage ../../modules/programs/t3code-nightly/package.nix {
      providerPackages = [
        config.agentHarnesses.codex.package
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.grok
        pkgs.nodejs
      ];
    })
  ];

  agentHarnesses.cliproxyHub.enable = false;
  agentHarnesses.pstack.modelsFile = ../../modules/programs/agents/shared/pstack-models-personal.md;

  home.username = "michaelvessia";
  home.homeDirectory = "/home/michaelvessia";
}
