{
  lib,
  hostName,
  isDarwin ? false,
  journalctlPath ? null,
}: let
  topology = builtins.fromJSON (builtins.readFile ./homelab/topology.json);
  journald = {
    journalctl_path = journalctlPath;
    storage = "file_storage";
    convert_message_bytes = true;
    operators = [
      {
        type = "filter";
        expr = ''body._SYSTEMD_UNIT == "opentelemetry-collector.service" || body.UNIT == "opentelemetry-collector.service"'';
      }
      {
        id = "host_name";
        type = "add";
        field = "resource[\"host.name\"]";
        value = hostName;
      }
      {
        id = "service_name";
        type = "add";
        field = "resource[\"service.name\"]";
        value = "${hostName}-journal";
      }
      {
        id = "user_unit";
        type = "copy";
        from = "body._SYSTEMD_USER_UNIT";
        to = "attributes[\"systemd.unit\"]";
        "if" = "body._SYSTEMD_USER_UNIT != nil";
      }
      {
        id = "system_unit";
        type = "copy";
        from = "body._SYSTEMD_UNIT";
        to = "attributes[\"systemd.unit\"]";
        "if" = "body._SYSTEMD_USER_UNIT == nil && body._SYSTEMD_UNIT != nil";
      }
      {
        type = "severity_parser";
        parse_from = "body.PRIORITY";
        "if" = "body.PRIORITY != nil";
        overwrite_text = true;
        mapping = {
          fatal = ["0" "1" "2"];
          error = "3";
          warn = "4";
          info = ["5" "6"];
        };
      }
      {
        id = "message";
        type = "copy";
        from = "body.MESSAGE";
        to = "body";
        "if" = "body.MESSAGE != nil";
      }
    ];
  };
  metricsSettings = {
    receivers.host_metrics = {
      collection_interval = "30s";
      scrapers =
        {
          cpu.metrics."system.cpu.utilization".enabled = true;
          memory.metrics."system.memory.utilization".enabled = true;
          filesystem.metrics."system.filesystem.utilization".enabled = true;
          disk = {};
          load = {};
          network = {};
          processes = lib.optionalAttrs isDarwin {
            # Created-process totals are supported only on Linux and OpenBSD.
            metrics."system.processes.created".enabled = false;
          };
        }
        # The Darwin paging backend exposes unpopulated swap fields as zero.
        # Omit unsupported paging measurements rather than report healthy swap.
        // lib.optionalAttrs (!isDarwin) {paging = {};};
    };
    processors = {
      memory_limiter = {
        check_interval = "1s";
        limit_mib = 192;
        spike_limit_mib = 48;
      };
      resourcedetection = {
        detectors = ["system"];
        timeout = "2s";
        override = false;
        system = {
          hostname_sources = ["os"];
          resource_attributes."host.id".enabled = true;
        };
      };
      resource.attributes = [
        {
          key = "host.name";
          value = hostName;
          action = "upsert";
        }
        {
          key = "service.name";
          value = "${hostName}-host";
          action = "upsert";
        }
      ];
      batch = {
        timeout = "10s";
        send_batch_size = 1024;
      };
    };
    exporters.otlp_http = {
      endpoint = "https://maple.${topology.network.publicDomain}";
    };
    service.pipelines.metrics = {
      receivers = ["host_metrics"];
      processors = ["memory_limiter" "resourcedetection" "resource" "batch"];
      exporters = ["otlp_http"];
    };
  };
  journalSettings = {
    receivers = {
      "journald/warnings" = journald // {priority = "warning";};
      "journald/services" =
        journald
        // {
          # Read priorities 5 and 6. The warning receiver reads priorities 0 through 4.
          priority = "notice..info";
          matches = [
            {_SYSTEMD_UNIT = "tailscaled.service";}
            {_SYSTEMD_UNIT = "sshd.service";}
            {_SYSTEMD_USER_UNIT = "t3code.service";}
          ];
        };
    };

    # The NixOS collector uses StateDirectory as its working directory.
    extensions.file_storage.directory = ".";
    service = {
      extensions = ["file_storage"];
      pipelines.logs = {
        receivers = ["journald/warnings" "journald/services"];
        processors = ["memory_limiter" "batch"];
        exporters = ["otlp_http"];
      };
    };
  };
in
  lib.recursiveUpdate metricsSettings (lib.optionalAttrs (!isDarwin && journalctlPath != null) journalSettings)
