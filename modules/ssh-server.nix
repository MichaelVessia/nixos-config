let
  algorithms = import ./ssh-algorithms.nix;
in {
  services.openssh = {
    hostKeys = [
      {
        type = "mldsa44-ed25519";
        path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
      }
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
    ];
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      HostKeyAlgorithms = algorithms.signature;
      PubkeyAcceptedAlgorithms = algorithms.signature;
      KexAlgorithms = algorithms.keyExchange;
    };
  };
}
