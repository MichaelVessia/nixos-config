{inputs, ...}: {
  imports = [inputs.hemoglowbin.homeModules.default];

  # Turn the Elgato Key Light Neo on while a camera is in use.
  services.hemoglowbin.enable = true;
}
