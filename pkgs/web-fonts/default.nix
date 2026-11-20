# Minimal latin+russian woff2 web fonts: Iosevka Extended (cv47=8 baked in) + Inter variable.
# nix build .#web-fonts && cp result/*.woff2 <project>/
{ runCommand, python3, iosevka-bin, inter, weights ? [ "Regular" "Bold" ] }:
runCommand "web-fonts" { nativeBuildInputs = [ (python3.withPackages (p: [ p.fonttools p.brotli ])) ]; } ''
  python3 -I ${./build.py} $out \
    ${iosevka-bin}/share/fonts/truetype \
    ${inter}/share/fonts/truetype \
    ${builtins.concatStringsSep "," weights}
''
