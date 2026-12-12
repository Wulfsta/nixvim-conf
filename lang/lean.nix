{ lib, pkgs, ... }:
{
  plugins = {
    # lean.nvim handles Lean 4 end-to-end: `leanls` LSP (via `lake serve`),
    # infoview, inlay hints. It also puts the lean4 toolchain on $PATH.
    # Note: `plugins.lsp.servers.leanls` is unsupported in nixvim, so the
    # plugin configuring the server itself is the intended route.
    lean = {
      enable = true;
      settings = {
        # Unicode abbreviations, e.g. \alpha -> α.
        abbreviations.enable = true;
      };
    };
  };
}