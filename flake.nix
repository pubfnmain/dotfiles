{
  description = "nix-darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # separate pin so yt-dlp can track site breakage fixes without bumping everything: `nix flake update nixpkgs-yt-dlp`
    nixpkgs-yt-dlp.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    prismlauncher.url = "github:Diegiwg/PrismLauncher-Cracked";
    prismlauncher.inputs.nixpkgs.follows = "nixpkgs";

    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nixvim.url = "github:nix-community/nixvim";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";

    ergo.url = "github:pubfnmain/ergo";
    ergo.inputs.nixpkgs.follows = "nixpkgs";

    nix-minecraft.url = "github:Infinidoge/nix-minecraft";
    nix-minecraft.inputs.nixpkgs.follows = "nixpkgs";

    # prebuilt release binary; `nix flake update rex` moves to the newest stable
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    rex.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nix-darwin, nixpkgs, nixpkgs-yt-dlp, home-manager, nixvim, ergo, nix-minecraft, prismlauncher, rex }:
  let
    username = "pubfnmain";
    specialArgs = { inherit self username; };

    ytDlpOverlay = { nixpkgs.overlays = [ (final: prev: { yt-dlp = nixpkgs-yt-dlp.legacyPackages.${prev.stdenv.hostPlatform.system}.yt-dlp; }) ]; };

    homeManager = {
      home-manager.useGlobalPkgs = true;
      home-manager.useUserPackages = true;
      home-manager.backupFileExtension = "backup";
      # ergo only builds for x86_64-linux, so modules get the flake and pc-1 picks the package
      home-manager.extraSpecialArgs = { inherit ergo; inherit prismlauncher; inherit rex; };
      home-manager.sharedModules = [
        nixvim.homeModules.nixvim
        # acknowledge nixvim runs on our nixpkgs (via follows), silences its pin-mismatch warning
        { programs.nixvim.nixpkgs.source = nixpkgs; }
      ];
      home-manager.users.${username} = import ./home;
    };
  in
  {
    packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] (system: {
      web-fonts = nixpkgs.legacyPackages.${system}.callPackage ./pkgs/web-fonts { };
      iosevka-extended = nixpkgs.legacyPackages.${system}.callPackage ./pkgs/iosevka-extended { };
    });

    darwinConfigurations."mac-1" = nix-darwin.lib.darwinSystem {
      inherit specialArgs;
      modules = [
        ./modules/common.nix
        ./hosts/mac-1
        ytDlpOverlay
        home-manager.darwinModules.home-manager
        homeManager
      ];
    };

    nixosConfigurations."pc-1" = nixpkgs.lib.nixosSystem {
      inherit specialArgs;
      modules = [
        ./modules/common.nix
        ./hosts/pc-1
        ytDlpOverlay
        nix-minecraft.nixosModules.minecraft-servers
        { nixpkgs.overlays = [ nix-minecraft.overlay ]; }
        home-manager.nixosModules.home-manager
        homeManager
      ];
    };
  };
}
