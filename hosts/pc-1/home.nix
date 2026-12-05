# home-manager config for pc-1 only; alacritty itself comes from home/default.nix
{ pkgs, ergo, prismlauncher, rex, ... }: {
  imports = [ rex.homeManagerModules.default ];

  # personal Rex server as user unit `rex`, also enables programs.rex (terminfo, ssh guard);
  # survives logout via linger in default.nix; reach from mac-1 as ssh://pubfnmain@pc-1
  services.rex.enable = true;
  # rex's own tailscale node (not tailscaled) for the iPhone app: https://rex-pc-1.<tailnet>.ts.net;
  # first start prints a sign-in link in `rex server status`; owner account only by default
  services.rex.tailscale = {
    enable = true;
    hostname = "rex-pc-1";
  };
  # rex's ssh guard lands in ~/.ssh/config, so remote hosts without xterm-rex get a known TERM
  programs.ssh = {
    enable = true;
    # no ~/.ssh/config existed before, so no legacy defaults to keep
    enableDefaultConfig = false;
  };

  home.packages = [
    pkgs.wmenu
    # gcc provides cc, which rustc links with; macOS gets it from the Xcode CLT
    pkgs.gcc
    # mac-1 uses the native macOS app from the telegram cask instead
    pkgs.telegram-desktop
    # electron; runs native Wayland via NIXOS_OZONE_WL in default.nix
    pkgs.discord
    # dig; macOS ships it in the base system
    pkgs.dnsutils
    # image viewer; macOS has Preview
    pkgs.imv
    # android IDE, pc-1 only
    pkgs.android-studio
    # database IDE, pc-1 only
    pkgs.jetbrains.datagrip
    # wallpaper, spawned from niri/config.kdl
    pkgs.swaybg
    # yt-dlp merges/remuxes streams through ffmpeg
    pkgs.yt-dlp
    pkgs.ffmpeg
    # video player; plays URLs through yt-dlp above
    pkgs.mpv
    # client for the prominence server in minecraft/default.nix
    # status bar, spawned by name from niri/config.kdl
    prismlauncher.packages.${pkgs.stdenv.hostPlatform.system}.default
    ergo.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # niri draws no titlebars, drop alacritty's client-side ones; mac-1 keeps native decorations
  programs.alacritty.settings.window.decorations = "None";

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

  # Remote Control server for claude.ai/code and the mobile app; logs via journalctl --user -u claude-remote-control
  systemd.user.services.claude-remote-control = {
    Unit.Description = "Claude Code Remote Control";
    Service = {
      ExecStart = "${pkgs.claude-code}/bin/claude remote-control";
      WorkingDirectory = "%h";
      Restart = "on-failure";
      RestartSec = 10;
      # user units get a bare PATH; give spawned sessions the same tools as the shell
      Environment = "PATH=%h/.cargo/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin";
    };
    Install.WantedBy = [ "default.target" ];
  };

  # based on upstream's default-config.kdl; niri ignores its built-in defaults once this file exists
  xdg.configFile."niri/config.kdl".source = ./niri/config.kdl;
  # fixed path for swaybg in niri/config.kdl
  xdg.dataFile."wallpaper.png".source = ../../wallpapers/wallpaper.png;
}
