# home-manager config for pc-1 only
{ config, pkgs, ergo, prismlauncher, rex, ... }: {
  imports = [ rex.homeManagerModules.default ];

  # personal Rex server as user unit `rex`, also enables programs.rex (terminfo, ssh guard);
  # survives logout via linger in default.nix; reach from mac-1 as ssh://pubfnmain@pc-1
  services.rex.enable = true;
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
    # openssl CLI; macOS ships LibreSSL's
    pkgs.openssl
    # image viewer; macOS has Preview
    pkgs.imv
    # android IDE, pc-1 only
    pkgs.android-studio
    # database IDE, pc-1 only
    pkgs.jetbrains.datagrip
    # official Linux beta, packaged from Anthropic's .deb
    (pkgs.callPackage ../../pkgs/claude-desktop { browser = config.programs.chromium.finalPackage; })
    # wallpaper, spawned from niri/config.kdl
    pkgs.swaybg
    # oh-my-pi coding agent, pc-1 only
    (pkgs.callPackage ../../pkgs/omp { })
    # client for the prominence server in minecraft/default.nix
    # status bar, spawned by name from niri/config.kdl
    prismlauncher.packages.${pkgs.stdenv.hostPlatform.system}.default
    ergo.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # foot is Wayland-only, so it lives here rather than in home/default.nix; mac-1 has no managed terminal
  programs.foot = {
    enable = true;
    settings = {
      main = {
        # no font-feature needed, cv47=8 is baked into pkgs/iosevka-extended
        font = "Iosevka Extended:size=12";
        pad = "20x20";
        # -A attaches to "main" if it exists, so closing foot only detaches
        shell = "tmux new-session -A -s main";
      };
      # niri draws no titlebars, drop foot's client-side ones too
      csd.preferred = "none";
      cursor.style = "block";
      # escape sequences tmux maps via user-keys, see programs.tmux in home/default.nix
      text-bindings = {
        "\\x1b[9001~" = "Mod4+d";
        "\\x1b[9002~" = "Mod4+Shift+d";
        "\\x1b[9003~" = "Mod4+t";
      };
      # Mellow palette, from mellow.nvim's colors.lua and Cursor/Visual groups
      colors-dark = {
        background = "161617";
        foreground = "c9c7cd";
        # text color, then cursor color
        cursor = "27272a c9c7cd";
        # foot needs both selection colors or neither, so foreground is Normal's fg
        selection-foreground = "c9c7cd";
        selection-background = "2a2a2d";
        regular0 = "27272a"; regular1 = "f5a191"; regular2 = "90b99f"; regular3 = "e6b99d";
        regular4 = "aca1cf"; regular5 = "e29eca"; regular6 = "ea83a5"; regular7 = "c1c0d4";
        bright0 = "353539"; bright1 = "ffae9f"; bright2 = "9dc6ac"; bright3 = "f0c5a9";
        bright4 = "b9aeda"; bright5 = "ecaad6"; bright6 = "f591b2"; bright7 = "cac9dd";
      };
    };
  };
  # # default emacs is Lucid/X11 via xwayland-satellite; pgtk talks Wayland natively
  # programs.emacs.package = pkgs.emacs-pgtk;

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

  # writes ~/.config/MangoHud/MangoHud.conf; package also comes from default.nix systemPackages
  programs.mangohud = {
    enable = true;
    settings.position = "top-right";
  };

  # based on upstream's default-config.kdl; niri ignores its built-in defaults once this file exists
  xdg.configFile."niri/config.kdl".source = ./niri/config.kdl;
  # whole dir, so swaybg in niri/config.kdl can pick a different image per output
  xdg.dataFile."wallpapers".source = ../../wallpapers;
}
