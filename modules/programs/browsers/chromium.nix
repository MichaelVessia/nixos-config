{
  lib,
  config,
  pkgs,
  ...
}: {
  # Chromium on Linux; macOS uses Homebrew Brave
  programs.chromium = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    enable = true;
    extensions = [
      {id = "ofoiklieachadcaeffficgjaajojpkpi";} # Trilium Web Clipper
      {id = "nngceckbapebfimnlniiiahkandclblb";} # Bitwarden
      {id = "eimadpbcbfnmbkopoojfekhnkhdbieeh";} # Dark Reader
      {id = "imfcckkmcklambpijbgcebggegggkgla";} # Monarch Money
      {id = "mnjggcdmjocbbbhaepdhchncahnbgone";} # SponsorBlock
      {id = "khncfooichmfjbepaaaebmommgaepoid";} # Unhook
    ];
  };
}
