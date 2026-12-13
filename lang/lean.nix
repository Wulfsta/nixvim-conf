{ lib, pkgs, ... }:
{
  plugins = {
    lean = {
      enable = true;
      settings = {
        # Unicode abbreviations, e.g. \alpha -> α.
        abbreviations.enable = true;
        # stop awful popup.
        infoview.autoopen = false;
      };
    };
  };
}
