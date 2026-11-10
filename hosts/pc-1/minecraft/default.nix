{ pkgs, lib, ... }:
let
  # pinned to 4.1.6: latest version that has both a server pack and a matching RU localization
  version = "4.1.6";

  curseforge = path: "https://mediafilez.forgecdn.net/files/${path}";

  clientPack = pkgs.fetchurl {
    url = curseforge "9363/437/Prominence-II-Hasturian-Era-v${version}.zip";
    hash = "sha256-es8DYg3l9zFuKAWzBN7jp2IJIQikP/WKGXcuU4s51sM=";
  };
  serverPack = pkgs.fetchurl {
    url = curseforge "9363/580/Prominence_II_Hasturian_Era_${version}_server_pack.zip";
    hash = "sha256-wAyqIy7WxPxYaDE0cIirRgb7Q9nrFF+x/VIbdcOX7TI=";
  };
  ruLocalization = pkgs.fetchurl {
    url = curseforge "9394/296/Prominence-2-RPG-Russian-Localization-${version}-beta3.zip";
    hash = "sha256-Vv+Tbsj84Jw+5JUieTpV6XA0F/2X3ArOFpfU5osgYMA=";
  };
  automodpack = pkgs.fetchurl {
    url = "https://cdn.modrinth.com/data/k68glP2e/versions/d60IlifN/automodpack-mc1.20.1-fabric-4.0.7.jar";
    hash = "sha512-YBk0KLrONU7rquIYvVXyB63e8DS98BkDs+ERF6/698hjzsaO8W6PY0Hq7gIEb50bPPSaIjqeRyza57ELdijmrw==";
  };

  # the client pack zip only lists its mods/resourcepacks/shaderpacks by CurseForge id;
  # client-files.json pins the ones missing from the server pack (client-only), rest come from the server sync
  clientFiles = map (f: f // {
    src = pkgs.fetchurl {
      inherit (f) url hash;
      # store names can't hold spaces, brackets or §
      name = lib.strings.sanitizeDerivationName f.name;
    };
  }) (lib.importJSON ./client-files.json);

  localize = "${pkgs.python3.interpreter} ${./localize.py}";

  server = pkgs.runCommand "prominence-server-${version}" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    mkdir -p $out loc
    unzip -q ${serverPack} 'mods/*' 'config/*' 'datapacks/*' 'defaultconfigs/*' -d $out
    cp ${automodpack} $out/mods/automodpack-mc1.20.1-fabric-4.0.7.jar
    unzip -q ${ruLocalization} -d loc
    ${localize} $out loc/*/config/prominence_localization
  '';

  # everything the client needs beyond the server's mods/, sent by AutoModpack from host-modpack/main
  client = pkgs.runCommand "prominence-client-${version}" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    mkdir -p $out loc
    unzip -q ${clientPack} 'overrides/*' -x 'overrides/modernfix/*' -d pack
    cp -r pack/overrides/. $out
    # already synced from the server's mods/
    for f in $out/mods/*; do
      if [ -e ${server}/mods/"$(basename "$f")" ]; then rm "$f"; fi
    done
    ${lib.concatMapStrings (f: ''
      install -Dm644 ${f.src} $out/${lib.escapeShellArg "${f.dir}/${f.name}"}
    '') clientFiles}
    unzip -q ${ruLocalization} -d loc
    cp -r loc/*/{config,mods,resources} $out
    ${localize} $out $out/config/prominence_localization
  '';
in
{
  services.minecraft-servers = {
    enable = false; # true;
    eula = true;
    openFirewall = true;
    servers.prominence = {
      enable = true;
      package = pkgs.fabricServers.fabric-1_20_1.override { loaderVersion = "0.19.3"; };
      jvmOpts = "-Xms4G -Xmx8G";
      serverProperties = {
        motd = "Prominence II: Hasturian Era";
        # flying mounts and wings trip vanilla's anti-fly kick
        allow-flight = true;
        # clients use offline accounts in prismlauncher
        online-mode = false;
      };
      # copied (not symlinked): mods write their configs, and AutoModpack doesn't walk symlinked dirs
      files = {
        "mods" = "${server}/mods";
        "config" = "${server}/config";
        "datapacks" = "${server}/datapacks";
        "defaultconfigs" = "${server}/defaultconfigs";
        "automodpack/host-modpack/main" = client;
        "automodpack/automodpack-server.json" = {
          format = pkgs.formats.json { };
          value = {
            DO_NOT_CHANGE_IT = 2;
            modpackName = "Prominence II";
            syncedFiles = [ "/mods/*.jar" ];
            # client keeps its own settings; the localizer also rewrites config/ on every launch
            allowEditsInFiles = [ "/options.txt" "/config/**" ];
          };
        };
      };
    };
  };
}
