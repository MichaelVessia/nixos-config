{
  signature = "ssh-mldsa44-ed25519";
  keyExchange = [
    "mlkem768x25519-sha256"
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
  ];
}
