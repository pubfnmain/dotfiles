# Iosevka Extended with character variants frozen into cmap, for apps without font-feature
# support (alacritty, niri, ergo). Family names unchanged, so it replaces iosevka-bin in fonts.packages.
# features: tag = 1-based alternate index; cv47 = 8 picks the tailed-serifed lowercase l
{ runCommand, python3, iosevka-bin, features ? { cv47 = 8; } }:
runCommand "iosevka-extended" { nativeBuildInputs = [ (python3.withPackages (p: [ p.fonttools ])) ]; } ''
  python3 -I ${./build.py} $out/share/fonts/truetype \
    ${iosevka-bin}/share/fonts/truetype \
    ${builtins.concatStringsSep "," (map (t: "${t}=${toString features.${t}}") (builtins.attrNames features))}
''
