{
  config,
  options,
  pkgs,
  username,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./minecraft # ./cloudflared.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "pc-1";
  time.timeZone = "Asia/Bishkek";
  # iwd only handles wifi auth, dhcpcd (NixOS default) still assigns addresses
  networking.wireless.iwd.enable = true;
  networking.firewall.allowedUDPPorts = [ 5353 ]; # mDNS for adb discovery

  services.tailscale = {
    enable = true;
    # Linux defaults to ignoring subnet routes (macOS accepts them); split-DNS server 192.168.1.201
    # sits behind debian-208's 192.168.1.0/24 route, so without this *.ipc lookups go out wlan0 and die
    extraSetFlags = [ "--accept-routes" ];
    # loosens rp_filter so replies arriving over tailscale0 for subnet routes aren't dropped
    useRoutingFeatures = "client";
  };
  services.openssh = {
    enable = true;
    # NixOS limits MACs to 3 etm algos; null falls back to OpenSSH defaults so older clients connect
    settings.Macs = null;
  };

  # proprietary userspace on the open kernel modules (required for this Blackwell card);
  # replaces nouveau, which has no HDMI 2.1 FRL and caps the Dell at 4K 60 Hz
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.latest;
  };

  # OpenRGB for motherboard/RAM/ARGB lighting; i2c-dev needed for SMBus devices (RAM, board)
  services.hardware.openrgb = {
    enable = true;
    motherboard = "intel";
  };
  hardware.i2c.enable = true;

  # stub ld.so for generic linux binaries, e.g. pnpm self-downloading the version a project pins
  programs.nix-ld.enable = true;
  # keep the default libs and add libcuda, so pip CUDA wheels (torch) find the driver
  programs.nix-ld.libraries = options.programs.nix-ld.libraries.default ++ [ config.hardware.nvidia.package ];

  # TUI login on tty1; lists the niri session that programs.niri registers
  services.displayManager.ly.enable = true;
  programs.niri.enable = true;
  # niri has no font option, its UI text is hardcoded to "sans 14px"; --replace-fail flags upstream changes on bump
  programs.niri.package = pkgs.niri.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/ui/{config_error_notification,exit_confirm_dialog,hotkey_overlay,mru,screenshot_ui}.rs \
        --replace-fail '"sans 14px"' '"Iosevka Extended 14px"'
    '';
  });
  # chromium/electron wrappers in nixpkgs switch to native Wayland when this is set
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    __GL_THREADED_OPTIMIZATIONS = "0";
  };

  programs.steam.enable = true;
  # Proton Wineland: native Wayland via winewayland; v3 build since this CPU has AVX2
  programs.steam.extraCompatPackages = [
    (pkgs.fetchzip {
      url = "https://github.com/nanomatters/proton-salkim/releases/download/wineland-11.0-20261211-hf1/proton-wineland-11.0-20261211-hf1-x86_64_v3.tar.xz";
      hash = "sha256-jPFE9tRZtNf3SNGouhM85JAbDL43SH/4nOng3dw38vQ=";
    })
  ];
  # gamemoderun: CPU governor/scheduler tweaks while a game runs; renice needs the daemon's polkit rules
  programs.gamemode.enable = true;
  # steam's client is X11-only; niri starts xwayland-satellite on demand when it's on PATH
  # mangohud: fps/frametime overlay, launch option `mangohud %command%`
  environment.systemPackages = [
    pkgs.xwayland-satellite
    pkgs.mangohud
    # fermion-research is a closed PyPI wheel, not in nixpkgs; uv fetches it into its cache on first run.
    # uv-managed python is a generic linux binary, so it runs on nix-ld and sees the libs above.
    # bump the pin by hand: `fermion serve neutrino-2` for the OpenAI API on :8000
    (pkgs.writeShellScriptBin "fermion" ''
      exec ${pkgs.uv}/bin/uv tool run --managed-python --python 3.13 --from fermion-research==0.3.28 fermion "$@"
    '')
  ];

  # Google as default search; recommended (not managed) so it stays changeable in settings
  programs.chromium = {
    enable = true;
    extraOptsRecommended = {
      DefaultSearchProviderEnabled = true;
      DefaultSearchProviderName = "Google";
      DefaultSearchProviderSearchURL = "https://www.google.com/search?q={searchTerms}";
      DefaultSearchProviderSuggestURL = "https://www.google.com/complete/search?output=chrome&q={searchTerms}";
    };
  };

  home-manager.users.${username} = {
    imports = [ ./home.nix ];
    programs.chromium = {
      package = pkgs.ungoogled-chromium;
      # force Wayland: NIXOS_OZONE_WL doesn't reach chromium in every launch path
      # and the X11 fallback fails, niri doesn't provide an X server
      commandLineArgs = [ "--ozone-platform=wayland" ];
      # merges with the shared list in home/default.nix; same crx pinning applies
      extensions = [
        {
          id = "fcoeoabgfenejglbffodgkkbkcdhcgfn"; # claude
          version = "1.0.109";
          crxPath = pkgs.fetchurl {
            name = "claude-1.0.109.crx";
            url = "https://clients2.googleusercontent.com/crx/blobs/ARGaeZLfs02BzU3akEIJvj1zye8eLCCnxIgalMl9RCMQFIvexAN5yllUykaJoeIlvtwmr3o4RNCtWdr4iRCng1SAHuZtgoyHzcXtZPPi9Eep4yv1Ue1OU_FGRiiN505GFb-IAMZSmuU0wMw4Ne1NKLt-nKaSgQdP26-FKA/FCOEOABGFENEJGLBFFODGKKBKCDHCGFN_1_0_109_0.crx";
            hash = "sha256-A23zTyr7lkf0KQMwCjgdEASwC1oMTbE1DV6Oi4KXoZA=";
          };
        }
      ];
    };
  };

  users.users.${username} = {
    isNormalUser = true;
    # wheel also grants iwctl access via iwd's D-Bus policy
    extraGroups = [ "wheel" ];
    shell = pkgs.fish;
    # starts user services at boot without a login, for claude-remote-control in home.nix
    linger = true;
    # key login from mac-1, no password prompt
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGnmn85OI2CspCtp/p7zPgGQskoKwwo5m8LhpFb6fnH2 pubfnmain@mac-01"
    ];
  };

  system.stateVersion = "25.11";
  nixpkgs.hostPlatform = "x86_64-linux";
}
