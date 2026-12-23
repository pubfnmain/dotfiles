{ lib, pkgs, ... }: {
  # enables BSD ls colors, its default LSCOLORS is ANSI so it follows the ghostty theme
  home.sessionVariables.CLICOLOR = "1";

  programs.ghostty = {
    # pkgs.ghostty is Linux-only
    package = pkgs.ghostty-bin;
    settings = {
      # nix owns the version, stop Sparkle updating the app
      auto-update = "off";
      font-size = 15;
      # Option keys send Alt (M-) instead of composing special chars
      macos-option-as-alt = true;
    };
  };

  # mkAfter keeps this after the shared paths, matching append order
  # nixpkgs chromium is Linux-only, the app comes from the ungoogled-chromium brew cask
  programs.chromium.package = null;

  # Homebrew is installed by hand, not by nix; shellenv puts brew on PATH and sets HOMEBREW_* vars
  programs.fish.shellInit = lib.mkAfter ''
    fish_add_path -Pa "$HOME/Library/Application Support/JetBrains/Toolbox/scripts"
    test -x /opt/homebrew/bin/brew; and /opt/homebrew/bin/brew shellenv fish | source
  '';
}
