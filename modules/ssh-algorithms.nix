{
  # Wave 1 transition: prefer post-quantum hybrid ML-DSA-44+Ed25519 while
  # accepting Ed25519 until every managed host has rotated host and user keys.
  signature = "ssh-mldsa44-ed25519,ssh-ed25519";
  keyExchange = [
    "mlkem768x25519-sha256"
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
  ];
}
