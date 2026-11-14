# system config shared by every host, nix-darwin and NixOS alike
{ pkgs, self, ... }: {
  environment.systemPackages = [ pkgs.vim ];
  environment.shells = [ pkgs.fish ];
  programs.fish.enable = true;

  # ibm-plex builds every Plex family (mono, serif, CJK...) unless narrowed
  fonts.packages = [ pkgs.iosevka-bin pkgs.inter (pkgs.ibm-plex.override { families = [ "sans" ]; }) ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nixpkgs.config.allowUnfree = true;

  system.configurationRevision = self.rev or self.dirtyRev or null;
}
