# @scalar/cli from npm; not in nixpkgs. package.json only pins it so package-lock.json can drive buildNpmPackage.
# Bump: edit version in package.json, `npm install --package-lock-only --ignore-scripts`, then fix npmDepsHash.
{ lib, buildNpmPackage, nodejs, makeWrapper, vacuum-go }:
buildNpmPackage {
  pname = "scalar-cli";
  version = (lib.importJSON ./package.json).dependencies."@scalar/cli";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./package.json ./package-lock.json ];
  };
  npmDepsHash = "sha256-XooU55QBS6pTOj4cLcdwU1T3OHbHpyoF+bAPFov7DRw=";
  # vacuum's postinstall downloads its binary, blocked in the sandbox; VACUUM_BINARY below replaces it
  npmFlags = [ "--ignore-scripts" ];
  dontNpmBuild = true;
  nativeBuildInputs = [ makeWrapper ];
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib $out/bin
    cp -r node_modules $out/lib/
    makeWrapper ${nodejs}/bin/node $out/bin/scalar \
      --add-flags $out/lib/node_modules/@scalar/cli/index.js \
      --set VACUUM_BINARY ${lib.getExe vacuum-go}
    runHook postInstall
  '';
  meta.mainProgram = "scalar";
}
