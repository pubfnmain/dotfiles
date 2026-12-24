# oh-my-pi coding agent, prebuilt bun binary from GitHub releases; not in nixpkgs.
# Left unpatched: patchelf can break bun's embedded payload, so it runs via nix-ld (hosts/pc-1/default.nix).
# Bump: change version, hash from the release's SHA256SUMS.txt (nix hash convert --to sri sha256:<hex>).
{ stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation rec {
  pname = "omp";
  version = "19.8.14";
  src = fetchurl {
    url = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-x64";
    sha256 = "91383cac9bee60ff5c4c8434a4121766828c4b1e2639c5ef4e0a85637c6a725a";
  };
  dontUnpack = true;
  dontStrip = true;
  dontPatchELF = true;
  installPhase = ''
    install -Dm755 $src $out/bin/omp
  '';
  meta.mainProgram = "omp";
  meta.platforms = [ "x86_64-linux" ];
}
