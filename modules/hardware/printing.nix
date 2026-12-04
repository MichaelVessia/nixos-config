# Printing Configuration
{...}: {
  services.printing.enable = true;

  hardware.printers = {
    ensurePrinters = [
      {
        name = "Brother_HL-L3270CDW";
        location = "Home";
        deviceUri = "ipp://192.168.1.138/ipp/print";
        model = "everywhere";
        ppdOptions = {
          PageSize = "Letter";
        };
      }
    ];
    ensureDefaultPrinter = "Brother_HL-L3270CDW";
  };
}
