# Memory limits for the T3 Code server and the agents it runs, on Linux.
#
# These settings are apart from t3.nix so that a host can take them without
# T3 telemetry. T3 writes t3code.service itself, so they are drop-ins.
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
  config,
  lib,
  pkgs,
  ...
}: {
  options.t3Memory.agentsMax = lib.mkOption {
    type = lib.types.str;
    default = "60%";
    description = "Hard memory cap for all T3 Code agents together, as a systemd MemoryMax value.";
  };

  config = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    xdg.configFile."systemd/user/t3code.service.d/90-nix-memory.conf".text = ''
      [Service]
      MemoryLow=2G
      MemoryMax=8G
      MemorySwapMax=1G
    '';

    xdg.configFile."systemd/user/app-t3code.slice.d/90-nix.conf".text = ''
      [Slice]
      MemoryMax=${config.t3Memory.agentsMax}
      MemorySwapMax=1G
    '';

    xdg.configFile."systemd/user/t3code-codex-.scope.d/90-nix.conf".text = ''
      [Scope]
      OOMPolicy=continue
    '';
  };
}
