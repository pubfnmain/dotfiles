# system config shared by every host, nix-darwin and NixOS alike
{ pkgs, self, ... }: {
  environment.systemPackages = [ pkgs.vim ];
  environment.shells = [ pkgs.fish ];
  programs.fish.enable = true;

  # ibm-plex builds every Plex family (mono, serif, CJK...) unless narrowed
  # iosevka-extended replaces iosevka-bin: only the Extended family, with cv47 baked in
  # nerd-fonts.symbols-only: icon glyphs for emacs doom-modeline (nerd-icons)
  fonts.packages = [ (pkgs.callPackage ../pkgs/iosevka-extended { }) pkgs.inter (pkgs.ibm-plex.override { families = [ "sans" ]; }) pkgs.nerd-fonts.symbols-only ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nixpkgs.config.allowUnfree = true;

  system.configurationRevision = self.rev or self.dirtyRev or null;
}
