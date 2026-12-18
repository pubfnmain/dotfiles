# Claude desktop app from Anthropic's apt repo (Linux beta); not in nixpkgs, no self-update on Linux.
# Bump: newest Version/Filename in
# https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages,
# then `nix store prefetch-file <deb url>` for the hash.
{ lib, stdenv, fetchurl, dpkg, autoPatchelfHook, makeWrapper, wrapGAppsHook3
, alsa-lib, at-spi2-atk, cups, gtk3, libdrm, libgbm, libnotify, libsecret, libxkbcommon
, libuuid, libglvnd, nss, nspr, systemd, xdg-utils, libx11, libxcomposite, libxdamage
, libxext, libxfixes, libxrandr, libxtst, libxcb, libxshmfence, pango, cairo, expat, dbus
, libseccomp, libcap_ng, pipewire
# the app narrows PATH to root-owned system dirs, so xdg-open can't find a browser from a user profile;
# xdg-open tries $BROWSER before giving up, so pass the browser package to get an absolute path
, browser ? null
}:
stdenv.mkDerivation rec {
  pname = "claude-desktop";
  version = "19.9903.1";

  src = fetchurl {
    url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
    hash = "sha256-i2Fb7nNWBjZIq8yvjoITv9C+oJX1f7JUFdCrIHozOuM=";
  };

  nativeBuildInputs = [ dpkg autoPatchelfHook makeWrapper wrapGAppsHook3 ];
  buildInputs = [
    alsa-lib at-spi2-atk cups gtk3 libdrm libgbm libnotify libsecret libxkbcommon
    libuuid nss nspr expat dbus pango cairo
    # virtiofsd (Cowork) and the native binding (screen capture)
    libseccomp libcap_ng pipewire
    libx11 libxcomposite libxdamage libxext libxfixes libxrandr libxtst libxcb libxshmfence
  ];
  dontWrapGApps = true;

  # plain tar extract: dpkg-deb -x fails on chrome-sandbox's setuid bit in the sandbox
  unpackPhase = "dpkg-deb --fsys-tarfile $src | tar -x --no-same-permissions --no-same-owner";

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp -r usr/lib usr/share $out/
    # chrome-sandbox needs setuid root, impossible in the store; electron falls back to the user-namespace sandbox
    rm $out/lib/claude-desktop/chrome-sandbox
    # wrapGAppsHook3 makes this a binary wrapper, which can't expand the usual NIXOS_OZONE_WL check;
    # niri has no X server, so let electron pick Wayland itself
    makeWrapper $out/lib/claude-desktop/claude-desktop $out/bin/claude-desktop \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libglvnd systemd ]} \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]} \
      ${lib.optionalString (browser != null) "--set-default BROWSER ${lib.getExe browser}"} \
      --add-flags "--ozone-platform-hint=auto --enable-wayland-ime"
    runHook postInstall
  '';

  meta = {
    description = "Desktop application for Claude.ai";
    homepage = "https://claude.ai";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "claude-desktop";
  };
}
