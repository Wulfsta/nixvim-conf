{ lib, pkgs, ... }:
{
  plugins = {
    lean = {
      enable = true;
      settings = {
        # Unicode abbreviations, e.g. \alpha -> α.
        abbreviations.enable = true;
      };
    };
  };
}
