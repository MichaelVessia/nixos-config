# T3 Code server settings
#
# T3 writes and updates t3code.service itself, so these settings are drop-ins
# that survive its updates.
#
# T3 binds 3773 when it is free and a random port otherwise (for example,
# while another server holds 3773). T3CODE_TAILSCALE_SERVE makes the server
# point Tailscale Serve at its current port on each start.
#
# T3 runs agents in app-t3code-agents.slice. Each server start sets that
# slice's memory limits near total RAM with `systemctl set-property --runtime`,
# which overrides drop-ins on that slice. When agents fill RAM, the server
# stalls on swap, clients drop, and the desktop app starts extra servers over
# SSH on the same database. So the cap is on the parent app-t3code.slice, which
# T3 does not change. The cap is hard, with little swap, so the kernel kills
# the largest agent process (usually a test worker). MemoryHigh throttles
# instead: the agents swap without end, and the disk I/O stalls the server too.
#
# T3 starts each agent scope with OOMPolicy=stop, so one kill stops the whole
# scope. Codex runs all threads in one shared app server in one scope, and T3
# does not restart it after it exits: every new Codex thread then fails with
# "Codex App Server process exited with code 0" until the server restarts. The
# drop-in keeps Codex scopes running, so only the killed process dies.
#
# The server itself leaks memory (35G after a day), and t3code.service is
# outside app-t3code.slice. So the service has its own hard cap: the kernel
# kills the server and Restart=always starts a new one, instead of letting it
# stall on swap.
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
  config = lib.mkMerge [
    (lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      xdg.configFile."systemd/user/t3code.service.d/90-nix.conf".text = ''
        [Service]
        Environment=T3CODE_TAILSCALE_SERVE=true
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "Environment=${name}=${value}") otlpEnv)}
        MemoryLow=2G
        MemoryMax=8G
        MemorySwapMax=1G
      '';

      xdg.configFile."systemd/user/app-t3code.slice.d/90-nix.conf".text = ''
        [Slice]
        MemoryMax=60%
        MemorySwapMax=1G
      '';

      xdg.configFile."systemd/user/t3code-codex-.scope.d/90-nix.conf".text = ''
        [Scope]
        OOMPolicy=continue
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
