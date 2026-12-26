# home-manager config shared by every host, OS-specific bits live in sibling files
{ config, lib, pkgs, ... }: {
  # imports = [ ./nvim ];
  # imports = [ ./emacs ];

  home.stateVersion = "25.11";

  home.packages = with pkgs; [
    # adb/fastboot; on pc-1 systemd's uaccess rules grant USB access, no adbusers group needed
    android-tools
    bitwarden-cli
    btop
    devenv
    dust
    just
    k9s
    kubectl
    nodejs
    obsidian
    pandoc
    pnpm
    postgresql
    python3
    uv
    (lib.hiPrio (callPackage ../pkgs/scalar-cli { }))
    rustup
    typst
    unzip
    _7zz-rar
    yt-dlp
    duckdb
    ffmpeg
    mpv
    # LSP servers for kak-lsp; nvim's live on nvim's PATH only. rust-analyzer comes from rustup
    gopls
    nixd
    clang-tools
    typescript-language-server
    vscode-langservers-extracted
  ];

  # settings.json is a read-only store link so removed keys don't linger; in-app /config and /plugin changes won't persist
  programs.claude-code = {
    enable = true;
    # global agent instructions, one source shared with other agents
    context = ../agents/AGENTS.md;
    settings = {
      theme = "dark";
      # /voice cannot write the read-only settings.json
      voice.enabled = true;
      enabledPlugins."rust-analyzer-lsp@claude-plugins-official" = true;
      enabledPlugins."frontend-design@claude-plugins-official" = true;
      # empty strings drop the commit trailer and PR footer; sessionUrl drops the Claude-Session link added in web/RC sessions
      attribution = { commit = ""; pr = ""; sessionUrl = false; };
    };
  };

  # rustup ships without a toolchain; pick stable once, later switches via `rustup default` stick
  home.activation.rustupDefault = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if ! ${pkgs.rustup}/bin/rustup default >/dev/null 2>&1; then
      run ${pkgs.rustup}/bin/rustup default stable
    fi
  '';

  programs.chromium = {
    enable = true;
    # ungoogled-chromium can't install from the Web Store, so pin the crx; bump version, url and hash together
    extensions = [
      {
        id = "nngceckbapebfimnlniiiahkandclblb"; # bitwarden
        version = "2026.10.2";
        crxPath = pkgs.fetchurl {
          name = "bitwarden-2026.10.2.crx";
          url = "https://clients2.googleusercontent.com/crx/blobs/ARGaeZKrZCDk7UJWQXzUQ8_0pOOy6h1s3wvynvj3vqcHsuSvjGAmX2lV7s6ji5YP7A7DtxD42g7KMQK_5GXm_vg2NDXXdpmUbI8KoV-GsJ1nYSJ_koU3RksuUv-S7IUYLaPkAMZSmuXJX4rmXGST-41wO8smk2xEA2h2yA/NNGCECKBAPEBFIMNLNIIIAHKANDCLBLB_2026_10_2_0.crx";
          hash = "sha256-HJlRefdYYxBMim44nhBQVoqCwNLAfWrPa2JwPSSUMMk=";
        };
      }
      {
        id = "ddkjiahejlhfcafbddmgiahcphecmpfh"; # ublock origin lite
        version = "2026.1223.54";
        crxPath = pkgs.fetchurl {
          name = "ublock-origin-lite-2026.1223.54.crx";
          url = "https://clients2.googleusercontent.com/crx/blobs/AVFY1MNzBUmg12i5Dc0gHXaeUabUHCacFyljmvfEbWWgdQHpDfpCi-F8f0Kk_TFScgtWAe-C0NANkTg9gGyzQB40yUwK8DMmPfF-ge6iBM18pTIVNteeGnLyZ-QGk_os3mNmAMZSmuVv7mays9pu8zS_1RO-BvVqX2kRRw/DDKJIAHEJLHFCAFBDDMGIAHCPHECMPFH_2026_1223_54_0.crx";
          hash = "sha256-8/nnN9nbf54QOsAQ069g4qv7LZ6OwEkXcH1JzDT7w8w=";
        };
      }
    ];
  };

  programs.fish = {
    enable = true;
    shellAliases.cd = "z";
    shellAliases.vi = "kak";
    # -P edits PATH directly, fish_user_paths always precedes PATH so -a alone wouldn't append
    shellInit = ''
      fish_add_path -P "$HOME/.cargo/bin"
      fish_add_path -Pa "$HOME/.pi/agent/bin" "$HOME/.local/bin"
    '';
    # an empty fish_greeting function suppresses the startup welcome message
    functions.fish_greeting = "";
    functions.uuid4 = "python3 -c 'import uuid; print(uuid.uuid4())'";
    # uuid7 needs python 3.14+
    functions.uuid7 = "python3 -c 'import uuid; print(uuid.uuid7())'";
    functions.init-cargo-workspace = ''
      if not test -e Cargo.toml
        printf '[workspace]\nresolver = "3"\nmembers = []\n' > Cargo.toml
      end
    '';
  };
  # fish hook is on by default once fish is enabled; nix-direnv caches `use flake` shells
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.gh.enable = true;
  programs.tmux = {
    enable = true;
    mouse = true;
    baseIndex = 1;
    escapeTime = 0;
    focusEvents = true;
    prefix = "C-Space";
    terminal = "tmux-256color";
    # restore layout after reboot; continuum must come after resurrect
    plugins = with pkgs.tmuxPlugins; [
      resurrect
      {
        plugin = continuum;
        extraConfig = ''
          set -g @continuum-restore 'on'
          set -g @continuum-save-interval '10'
        '';
      }
    ];
    extraConfig = ''
      # foot text-bindings send these for Super+d / Super+Shift+d / Super+t; tmux has no Super modifier
      set -s user-keys[0] "\e[9001~"
      set -s user-keys[1] "\e[9002~"
      set -s user-keys[2] "\e[9003~"
      bind -n User0 split-window -h -c "#{pane_current_path}"
      bind -n User1 split-window -v -c "#{pane_current_path}"
      bind -n User2 new-window -c "#{pane_current_path}"
      bind h select-pane -L
      bind j select-pane -D
      bind k select-pane -U
      bind l select-pane -R

      set -g renumber-windows on
      set -g status-position top
      set -g status-left ""
      set -g status-right ""
      set -g status-justify centre
      set -as terminal-features ",foot*:RGB"
      # pass modified keys (C-Enter, S-Enter...) through to apps; foot speaks modifyOtherKeys
      set -s extended-keys on
      set -as terminal-features ",foot*:extkeys"

      # Mellow palette, mirrors foot's colors
      set -g status-style "bg=#161617,fg=#c9c7cd"
      set -g window-status-current-style "bg=#2a2a2d,fg=#aca1cf,bold"
      set -g pane-border-style "fg=#27272a"
      set -g pane-active-border-style "fg=#aca1cf"
      set -g message-style "bg=#2a2a2d,fg=#c9c7cd"
      set -g mode-style "bg=#2a2a2d,fg=#c9c7cd"
    '';
  };
  programs.zoxide.enable = true;
  # second editor alongside nvim; nvim stays $EDITOR
  programs.kakoune = {
    enable = true;
    # menu scrollbar is hardcoded in terminal_ui.cc, no option disables it; blank its glyphs
    package = pkgs.kakoune-unwrapped.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/terminal_ui.cc --replace-fail 'is_mark ? "█" : "░"' 'is_mark ? " " : " "'
      '';
    });
    config = {
      # mirror nvim: relative numbers, 2-space indent, tabs 4 cols wide
      numberLines = { enable = true; relative = true; };
      indentWidth = 2;
      tabStop = 4;
      colorScheme = "mellow";
    };
    # wrapper puts kak-lsp on PATH; its built-in server table picks a server per filetype
    plugins = [ pkgs.kakounePlugins.kakoune-lsp ];
    extraConfig = ''
      eval %sh{kak-lsp}
      lsp-enable
      # tab cycles completion only while menu open, so plain tab still indents
      hook global InsertCompletionShow .* %{
        map window insert <tab> <c-n>
        map window insert <s-tab> <c-p>
      }
      hook global InsertCompletionHide .* %{
        unmap window insert <tab> <c-n>
        unmap window insert <s-tab> <c-p>
      }
    '';
  };
  # kakoune picks up user colorschemes from ~/.config/kak/colors
  xdg.configFile."kak/colors/mellow.kak".source = ./kakoune/mellow.kak;
  programs.go.enable = true;
  programs.git = {
    enable = true;
    settings = {
      user.name = "Dan. K.";
      user.email = "pubfnmain@gmail.com";
      init.defaultBranch = "main";
    };
  };
  programs.jujutsu = {
    enable = true;
    # jj doesn't read git's user config
    settings.user = {
      name = config.programs.git.settings.user.name;
      email = config.programs.git.settings.user.email;
    };
  };
}
