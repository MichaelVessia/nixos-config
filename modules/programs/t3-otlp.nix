let
  topology = builtins.fromJSON (builtins.readFile ../homelab/topology.json);
  mapleUrl = "https://maple.${topology.network.publicDomain}";
in {
  T3CODE_OTLP_TRACES_URL = "${mapleUrl}/v1/traces";
  T3CODE_OTLP_METRICS_URL = "${mapleUrl}/v1/metrics";
  T3CODE_OTLP_LOGS_URL = "${mapleUrl}/v1/logs";
  T3CODE_OTLP_PROTOCOL = "http/protobuf";
}
