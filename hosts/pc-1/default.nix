{ pkgs, username, ... }: {
  imports = [ ./hardware-configuration.nix ./minecraft /* ./cloudflared.nix */ ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "pc-1";
  time.timeZone = "Asia/Bishkek";
  # iwd only handles wifi auth, dhcpcd (NixOS default) still assigns addresses
  networking.wireless.iwd.enable = true;
  networking.firewall.allowedUDPPorts = [ 5353 ];  # mDNS for adb discovery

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

  # maps tailnet HTTPS :7297 to the home-manager rex server's Serve socket (hosts/pc-1/home.nix);
  # rex's NixOS module has this unit, its home-manager module doesn't. 7297 not 443 so caddy's
  # port stays free. Waits for tailscaled to be online; Serve config persists, stop removes it
  systemd.services.rex-tailscale-serve = {
    description = "Rex Tailscale Serve";
    after = [ "tailscaled.service" ];
    requires = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStartPre = "${pkgs.tailscale}/bin/tailscale wait";
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --bg --https=7297 unix:/run/user/1000/rex-serve.sock";
      ExecStop = "${pkgs.tailscale}/bin/tailscale serve --https=7297 off";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  # proprietary userspace on the open kernel modules (required for this Blackwell card);
  # replaces nouveau, which has no HDMI 2.1 FRL and caps the Dell at 4K 60 Hz
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
  };

  # OpenRGB for motherboard/RAM/ARGB lighting; i2c-dev needed for SMBus devices (RAM, board)
  services.hardware.openrgb = {
    enable = true;
    motherboard = "intel";
  };
  hardware.i2c.enable = true;

  # stub ld.so for generic linux binaries, e.g. pnpm self-downloading the version a project pins
  programs.nix-ld.enable = true;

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
  # steam's client is X11-only; niri starts xwayland-satellite on demand when it's on PATH
  environment.systemPackages = [ pkgs.xwayland-satellite ];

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
  };

  system.stateVersion = "25.11";
  nixpkgs.hostPlatform = "x86_64-linux";
}
