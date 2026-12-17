{
  config,
  pkgs,
  username,
  ...
}:
{
  # users.users.*.shell needs knownUsers, which nix-darwin says not to use for admin users
  system.activationScripts.postActivation.text = ''
    dscl . -create /Users/${username} UserShell /run/current-system/sw/bin/fish
    # nix-darwin's tailscale module has no extraSetFlags; prefs persist in tailscaled state.
    # Daemon may still be starting on first switch, so retry briefly and never fail activation
    for _ in 1 2 3 4 5; do
      ${config.services.tailscale.package}/bin/tailscale set --accept-routes && break
      sleep 1
    done || true
  '';

  system.primaryUser = username;

  services.tailscale.enable = true;
  services.openssh.enable = true;

  # applies after logout/login
  system.defaults.NSGlobalDomain.AppleInterfaceStyle = "Dark";
  system.defaults.NSGlobalDomain.AppleInterfaceStyleSwitchesAutomatically = false;

  # hidutil mapping; nix-darwin's activate-system daemon reapplies it at boot
  system.keyboard.enableKeyMapping = true;
  system.keyboard.remapCapsLockToControl = true;

  # Google as default search; unforced user defaults load as recommended policy, changeable in settings
  system.defaults.CustomUserPreferences."org.chromium.Chromium" = {
    DefaultSearchProviderEnabled = true;
    DefaultSearchProviderName = "Google";
    DefaultSearchProviderSearchURL = "https://www.google.com/search?q={searchTerms}";
    DefaultSearchProviderSuggestURL = "https://www.google.com/complete/search?output=chrome&q={searchTerms}";
  };
  # Rex keeps settings in user defaults; written on switch, quit Rex first or it may write old values back
  system.defaults.CustomUserPreferences."com.superlogical.rex" = {
    "Workspace.darkThemeID" = "merino-dark";
    "Workspace.lightThemeID" = "merino-light";
    "Workspace.interfaceStyle" = "useTheme";
    # width isn't a style option in Rex, so the full face name selects Extended
    "Workspace.terminalFontName" = "Iosevka Extended";
    "Workspace.terminalFontPointSize" = 15;
    "Workspace.tabStyle" = "horizontal";
    "Workspace.tabBarEdge" = "top";
    "Workspace.tabIconTintMode" = "off";
    "Workspace.sidebarPosition" = "left";
    "Workspace.sidebarCollapsed" = false;
    "Workspace.activityGrouping" = "priority";
    "rex.agents.names-sessions" = false;
    # brew owns updates
    SUAutomaticallyUpdate = false;
    SUEnableAutomaticChecks = false;
  };
  # apps missing from nixpkgs; nix-darwin drives brew but Homebrew itself is installed by hand
  homebrew = {
    enable = true;
    # zap removes casks dropped from the list below, including their app data
    onActivation.cleanup = "zap";
    # telegram is the native macOS client, not the Qt telegram-desktop pc-1 gets from nixpkgs
    casks = [
      "affinity"
      "discord"
      "rex-app"
      "steam"
      "telegram"
      "ungoogled-chromium"
    ];
  };

  # Remote Control server for claude.ai/code and the mobile app; sessions die if the Mac sleeps,
  # caffeinate -i blocks idle sleep while it runs (lid-close sleep still wins)
  launchd.user.agents.claude-remote-control.serviceConfig = {
    ProgramArguments = [
      "/usr/bin/caffeinate"
      "-i"
      "${pkgs.claude-code}/bin/claude"
      "remote-control"
    ];
    WorkingDirectory = "/Users/${username}";
    # launchd agents get a bare PATH; give spawned sessions the same tools as the shell
    EnvironmentVariables.PATH = "/Users/${username}/.cargo/bin:/etc/profiles/per-user/${username}/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
    RunAtLoad = true;
    KeepAlive = true;
    StandardOutPath = "/Users/${username}/Library/Logs/claude-remote-control.log";
    StandardErrorPath = "/Users/${username}/Library/Logs/claude-remote-control.log";
  };

  users.users.${username}.home = "/Users/${username}";

  system.stateVersion = 6;
  nixpkgs.hostPlatform = "aarch64-darwin";

  home-manager.users.${username}.imports = [ ../../home/darwin.nix ];
}
