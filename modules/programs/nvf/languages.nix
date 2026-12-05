{
  programs.nvf.settings.vim = {
    treesitter = {
      enable = true;
      highlight.enable = true;
      indent.enable = true;
    };

    languages = {
      enableDAP = false;
      enableExtraDiagnostics = false;
      enableFormat = false;
      enableTreesitter = true;

      nix = {
        enable = true;
        lsp.servers = ["nixd"];
      };
      typescript = {
        enable = true;
        lsp.servers = ["typescript-language-server"];
      };
      tsx = {
        enable = true;
        lsp.servers = ["typescript-language-server"];
      };
      go.enable = true;
      python.enable = true;
      lua.enable = true;
      bash.enable = true;
      yaml.enable = true;

      json = {
        enable = true;
        lsp.enable = false;
      };
      markdown = {
        enable = true;
        lsp.enable = false;
      };
      toml = {
        enable = true;
        lsp.enable = false;
      };
    };
  };
}
