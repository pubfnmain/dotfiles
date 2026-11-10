# home-manager config for pc-1 only; ghostty itself comes from home/default.nix
{ pkgs, ergo, prismlauncher, ... }: {
  home.packages = [
    pkgs.wmenu
    # gcc provides cc, which rustc links with; macOS gets it from the Xcode CLT
    pkgs.gcc
    # mac-1 uses the native macOS app from the telegram cask instead
    pkgs.telegram-desktop
    # dig; macOS ships it in the base system
    pkgs.dnsutils
    # client for the prominence server in minecraft/default.nix
    # status bar, spawned by name from niri/config.kdl
    prismlauncher.packages.${pkgs.stdenv.hostPlatform.system}.default
    ergo.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # writes gtk3/4 prefer-dark and dconf color-scheme, which the portal hands to chromium/electron
  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  # installs the theme and sets it for gtk and XCURSOR_*; niri draws its own cursor from the matching block in niri/config.kdl
  home.pointerCursor = {
    enable = true;
    package = pkgs.capitaine-cursors;
    name = "capitaine-cursors";
    size = 36;
    gtk.enable = true;
  };

  # based on upstream's default-config.kdl; niri ignores its built-in defaults once this file exists
  xdg.configFile."niri/config.kdl".source = ./niri/config.kdl;
}
