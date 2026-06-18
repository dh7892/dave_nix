{
  plugins.lsp = {
    enable = true;
    servers = {
      nixd.enable = true;
      pyrefly = {
        enable = true;
        package = null;
        cmd = ["pyrefly" "lsp"];
      };
      pyright = {
  enable = true;
  settings = {
    python = {
      analysis = {
        autoSearchPaths = true;
        useLibraryCodeForTypes = true;
        diagnosticMode = "workspace";
        typeCheckingMode = "off";
          };
        };
      };
    };
      ruff = {
        enable = true;
        package = null;
        cmd = ["ruff" "server"];
      };
      rust_analyzer.enable = false;
      rust_analyzer.installCargo = true;
      rust_analyzer.installRustc = true;
      gopls.enable = true;
    };
    keymaps.lspBuf = {
      K = "hover";
      gD = "references";
      gd = "definition";
      gi = "implementation";
    };
  };
  plugins.lsp-format.enable = true;
  plugins.lsp-lines.enable = true;
}
