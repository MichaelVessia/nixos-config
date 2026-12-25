# T3 Code server settings
#
# T3 writes and updates t3code.service itself, so these settings are drop-ins
# that survive its updates.
#
# T3 binds 3773 when it is free and a random port otherwise (for example,
# while another server holds 3773). T3CODE_TAILSCALE_SERVE makes the server
# point Tailscale Serve at its current port on each start.
{
  lib,
  osConfig,
  pkgs,
  ...
}: let
  otlpEnv =
    (import ./t3-otlp.nix)
    // {OTEL_RESOURCE_ATTRIBUTES = "host.name=${osConfig.networking.hostName}";};
  setLaunchdEnv = lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "/bin/launchctl setenv ${name} ${lib.escapeShellArg value}") otlpEnv);
in {
  imports = [./t3-memory.nix];

  config = lib.mkMerge [
    (lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      xdg.configFile."systemd/user/t3code.service.d/90-nix.conf".text = ''
        [Service]
        Environment=T3CODE_TAILSCALE_SERVE=true
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "Environment=${name}=${value}") otlpEnv)}
      '';
    })

    (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      home.sessionVariables = otlpEnv;

      launchd.agents.t3code-otlp-env = {
        enable = true;
        config = {
          ProgramArguments = ["/bin/sh" "-ec" setLaunchdEnv];
          RunAtLoad = true;
        };
      };

      # Apply the variables before reload returns, even if the agent is unchanged.
      home.activation.t3codeOtlpEnv = lib.hm.dag.entryAfter ["setupLaunchAgents"] ''
        if /bin/launchctl print "gui/$UID" >/dev/null 2>&1; then
          run /bin/sh -ec ${lib.escapeShellArg setLaunchdEnv}
        fi
      '';
    })
  ];
}
