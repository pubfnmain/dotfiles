# home-manager config shared by every host, OS-specific bits live in sibling files
{ config, lib, pkgs, ... }: {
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
    (lib.hiPrio (callPackage ../pkgs/scalar-cli { }))
    rustup
    typst
    unzip
    _7zz-rar
    yt-dlp
    ffmpeg
    mpv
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

  programs.alacritty = {
    enable = true;
    settings = {
      window.padding = { x = 20; y = 20; };
      # no font-feature option, cv47=8 is baked into pkgs/iosevka-extended
      font = {
        normal.family = "Iosevka Extended";
        size = lib.mkDefault 12;
      };
      cursor.style.shape = "Block";
      # Mellow palette, copied from Ghostty's bundled theme
      colors = {
        primary = { background = "#161617"; foreground = "#c9c7cd"; };
        cursor = { text = "#161617"; cursor = "#cac9dd"; };
        selection = { text = "#c1c0d4"; background = "#2a2a2d"; };
        normal = {
          black = "#27272a"; red = "#f5a191"; green = "#90b99f"; yellow = "#e6b99d";
          blue = "#aca1cf"; magenta = "#e29eca"; cyan = "#ea83a5"; white = "#c1c0d4";
        };
        bright = {
          black = "#424246"; red = "#ffae9f"; green = "#9dc6ac"; yellow = "#f0c5a9";
          blue = "#b9aeda"; magenta = "#ecaad6"; cyan = "#f591b2"; white = "#cac9dd";
        };
      };
    };
  };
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
    ];
  };

  programs.fish = {
    enable = true;
    shellAliases.cd = "z";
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
  programs.zellij = {
    enable = true;
    # zellij ignores the terminal theme for its own UI, so mirror alacritty's Mellow palette
    settings.theme = "mellow";
    themes.mellow = ''
      themes {
        mellow {
          fg "#c9c7cd"
          bg "#2a2a2d"
          black "#161617"
          red "#f5a191"
          green "#90b99f"
          yellow "#e6b99d"
          blue "#aca1cf"
          magenta "#e29eca"
          cyan "#ea83a5"
          white "#c1c0d4"
          orange "#ffae9f"
        }
      }
    '';
  };
  programs.emacs = {
    enable = true;
    extraPackages = epkgs: with epkgs; [
      magit
      dirvish
      agent-shell
      meow
      ef-themes
      ghostel
      nyan-mode
      corfu
      dashboard
      flycheck
      # eglot reports to flymake; this routes its diagnostics into flycheck
      flycheck-eglot
      flycheck-inline
      eldoc-box
      envrc
      # eglot only attaches in these major modes; Emacs has none built in for nix
      nix-mode
      go-mode
      rust-mode
      markdown-mode
    ];
    extraConfig = ''
      ;;; -*- lexical-binding: t -*-
      ;; Emacs 31 warns about files without the cookie above

      (set-face-attribute 'default nil :family "Iosevka Extended" :height 120)
      (tool-bar-mode -1)
      (menu-bar-mode -1)
      (add-to-list 'default-frame-alist '(undecorated . t))
      (setq display-line-numbers-type 'relative)
      (global-display-line-numbers-mode 1)

      ;; no foo~ backups, #foo# auto-saves or .#foo lockfiles next to edited files
      (setq make-backup-files nil
            auto-save-default nil
            create-lockfiles nil)

      ;; literal tabs display 4 cols wide; spaces elsewhere, tabs in C and Go
      (setq-default tab-width 4
                    indent-tabs-mode nil)
      (add-hook 'c-mode-common-hook
                (lambda () (setq indent-tabs-mode t c-basic-offset 4)))
      (add-hook 'go-mode-hook (lambda () (setq indent-tabs-mode t)))

      (require 'ef-themes)
      ;; ef-themes (built on modus) override markdown/org heading faces, so heading
      ;; sizes must come from here; read at load-theme time
      (setq modus-themes-headings
            '((1 . (2.0)) (2 . (1.7)) (3 . (1.4)) (4 . (1.1)) (t . (1.0))))
      (load-theme 'ef-dream t)
      (scroll-bar-mode -1)

      ;; meow ships no default keys; this is its qwerty template
      (require 'meow)
      (setq meow-cheatsheet-layout meow-cheatsheet-layout-qwerty)
      ;; special modes (magit, dired) run in motion state: native keys stay, only j/k move
      (meow-motion-define-key
       '("j" . meow-next)
       '("k" . meow-prev)
       '("<escape>" . ignore))
      (meow-leader-define-key
       ;; SPC j/k reach the motion-mode commands that j/k above shadow
       '("j" . "H-j")
       '("k" . "H-k")
       ;; g is taken by meow-cancel-selection, so vim's gd lives here; M-, jumps back
       '("d" . xref-find-definitions)
       '("1" . meow-digit-argument)
       '("2" . meow-digit-argument)
       '("3" . meow-digit-argument)
       '("4" . meow-digit-argument)
       '("5" . meow-digit-argument)
       '("6" . meow-digit-argument)
       '("7" . meow-digit-argument)
       '("8" . meow-digit-argument)
       '("9" . meow-digit-argument)
       '("0" . meow-digit-argument)
       '("/" . meow-keypad-describe-key)
       '("?" . meow-cheatsheet))
      (meow-normal-define-key
       '("0" . meow-expand-0)
       '("9" . meow-expand-9)
       '("8" . meow-expand-8)
       '("7" . meow-expand-7)
       '("6" . meow-expand-6)
       '("5" . meow-expand-5)
       '("4" . meow-expand-4)
       '("3" . meow-expand-3)
       '("2" . meow-expand-2)
       '("1" . meow-expand-1)
       '("-" . negative-argument)
       '(";" . meow-reverse)
       '("," . meow-inner-of-thing)
       '("." . meow-bounds-of-thing)
       '("[" . meow-beginning-of-thing)
       '("]" . meow-end-of-thing)
       '("a" . meow-append)
       '("A" . meow-open-below)
       '("b" . meow-back-word)
       '("B" . meow-back-symbol)
       '("c" . meow-change)
       '("d" . meow-delete)
       '("D" . meow-backward-delete)
       '("e" . meow-next-word)
       '("E" . meow-next-symbol)
       '("f" . meow-find)
       '("g" . meow-cancel-selection)
       '("G" . meow-grab)
       '("h" . meow-left)
       '("H" . meow-left-expand)
       '("i" . meow-insert)
       '("I" . meow-open-above)
       '("j" . meow-next)
       '("J" . meow-next-expand)
       '("k" . meow-prev)
       ;; K shows eglot docs where eglot runs, else meow's prev-expand
       '("K" . (lambda (arg)
                 (interactive "P")
                 (if (and (fboundp 'eglot-managed-p) (eglot-managed-p))
                     (eldoc-box-help-at-point)
                   (meow-prev-expand arg))))
       '("l" . meow-right)
       '("L" . meow-right-expand)
       '("m" . meow-join)
       '("n" . meow-search)
       '("o" . meow-block)
       '("O" . meow-to-block)
       '("p" . meow-yank)
       '("q" . meow-quit)
       '("Q" . meow-goto-line)
       '("r" . meow-replace)
       '("R" . meow-swap-grab)
       '("s" . meow-kill)
       '("t" . meow-till)
       '("u" . meow-undo)
       '("U" . meow-undo-in-selection)
       '("v" . meow-visit)
       '("w" . meow-mark-word)
       '("W" . meow-mark-symbol)
       '("x" . meow-line)
       '("X" . meow-goto-line)
       '("y" . meow-save)
       '("Y" . meow-sync-grab)
       '("z" . meow-pop-selection)
       '("'" . repeat)
       '("<escape>" . ignore))
      ;; ghostel would start in normal state, where SPC is leader and letters are commands;
      ;; insert passes keys to the terminal, ESC still drops to normal to move over scrollback
      (add-to-list 'meow-mode-state-list '(ghostel-mode . insert))
      (meow-global-mode 1)

      (dirvish-override-dired-mode)

      (nyan-mode 1)

      (require 'dashboard)
      (dashboard-setup-startup-hook)

      ;; popup as you type; default corfu waits for an explicit completion-at-point
      (setq corfu-auto t
            corfu-auto-delay 0.2
            corfu-auto-prefix 1)
      (global-corfu-mode 1)

      ;; absolute store paths: Emacs.app launched from Finder doesn't inherit the shell PATH
      (with-eval-after-load 'eglot
        (add-to-list 'eglot-server-programs '(nix-mode "${pkgs.nixd}/bin/nixd"))
        (add-to-list 'eglot-server-programs '(go-mode "${pkgs.gopls}/bin/gopls"))
        (add-to-list 'eglot-server-programs '(rust-mode "${pkgs.rust-analyzer}/bin/rust-analyzer"))
        (add-to-list 'eglot-server-programs '((c-mode c-ts-mode c++-mode c++-ts-mode) "${pkgs.clang-tools}/bin/clangd")))
      (global-flycheck-mode 1)
      (global-flycheck-eglot-mode 1)
      ;; errors under the offending line instead of the echo area
      (add-hook 'flycheck-mode-hook #'flycheck-inline-mode)
      ;; eldoc still fills its doc buffer (eldoc-box reads it), just not the echo area
      (setq eldoc-display-functions '(eldoc-display-in-buffer))
      (add-hook 'nix-mode-hook #'eglot-ensure)
      (add-hook 'go-mode-hook #'eglot-ensure)
      (add-hook 'rust-mode-hook #'eglot-ensure)
      (add-hook 'c-mode-hook #'eglot-ensure)
      (add-hook 'c++-mode-hook #'eglot-ensure)

      ;; gfm-mode for all markdown: GitHub dialect (fenced code, tables, task lists)
      (add-to-list 'auto-mode-alist '("\\.\\(md\\|markdown\\)\\'" . gfm-mode))
      (setq markdown-command "${pkgs.pandoc}/bin/pandoc"
            markdown-header-scaling t
            markdown-fontify-code-blocks-natively t
            markdown-hide-markup t)

      (setq agent-shell-anthropic-claude-acp-command '("${pkgs.claude-agent-acp}/bin/claude-agent-acp"))
      (setq agent-shell-anthropic-default-session-mode-id "auto")
      (setq agent-shell-preferred-agent-config 'claude-code)

      ;; a running Emacs keeps the load-path of the store path it started from,
      ;; so ask the current profile's emacs where the new site-lisp lives
      (defun reload-emacs-config ()
        "Reload home-manager config and packages from the current profile."
        (interactive)
        (let* ((default-el (string-trim (shell-command-to-string
                                         "emacs --batch --eval '(princ (locate-library \"default.el\" t))'")))
               (dir (file-name-directory default-el)))
          (unless (file-exists-p default-el)
            (user-error "default.el not found: %s" default-el))
          (load (expand-file-name "subdirs.el" dir) nil t)
          (dolist (f (file-expand-wildcards (expand-file-name "elpa/*/*-autoloads.el" dir)))
            (load f nil t))
          (load default-el)))

      ;; per-buffer env from the project's .envrc (use flake / use devenv), so eglot
      ;; servers see the devShell; store path because Finder-launched Emacs lacks PATH.
      ;; last in config: its hook then runs before eglot-ensure and other mode hooks
      (setq envrc-direnv-executable "${config.programs.direnv.package}/bin/direnv")
      (envrc-global-mode)
    '';
  };
  programs.zoxide.enable = true;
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
  programs.nixvim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    opts = {
      number = true;
      relativenumber = true;
      # default 2-space indent (css, js etc.); built-in ftplugins set go (tab), python/rust (4)
      expandtab = true;
      shiftwidth = 2;
      # literal tabs (Go, Makefiles) display 4 cols wide; indenting still uses shiftwidth
      tabstop = 4;
      swapfile = false;
      # no statusline, tabline and cmdline cover what it showed
      laststatus = 0;
      # vertical splits (incl. rest.nvim results) open on the right
      splitright = true;
      # yank/paste go through system clipboard (pbcopy on macOS)
      clipboard = "unnamedplus";
    };

    globals.mapleader = " ";

    # nixvim has no mellow module, load plugin directly to match alacritty theme
    extraPlugins = [
      pkgs.vimPlugins.mellow-nvim
      # local file tree, see home/nvim/filetree
      (pkgs.vimUtils.buildVimPlugin { name = "filetree"; src = ./nvim/filetree; })
    ];
    colorscheme = "mellow";
    plugins.treesitter = {
      enable = true;
      # nixvim defaults these to off; without highlight, parsers sit unused
      highlight.enable = true;
      indent.enable = true;
    };
    plugins.nvim-autopairs.enable = true;
    # treesitter-based, so it works in jsx/tsx/svelte/html
    plugins.ts-autotag.enable = true;
    plugins.telescope = {
      enable = true;
      keymaps = {
        "<leader>ff" = "find_files";
        "<leader>fg" = "live_grep";
        "<leader>fb" = "buffers";
        "<leader>fh" = "help_tags";
      };
    };
    # telescope's live_grep needs rg; fd speeds up find_files
    dependencies.ripgrep.enable = true;
    dependencies.fd.enable = true;
    plugins.gitsigns = {
      enable = true;
      # inline blame for the cursor line
      settings.current_line_blame = true;
    };
    # git UI inside nvim, replaces lazygit
    plugins.neogit.enable = true;
    keymaps = [
      { mode = "n"; key = "<leader>gb"; action = "<cmd>Gitsigns blame<CR>"; options.desc = "Git blame (file)"; }
      { mode = "n"; key = "<leader>gl"; action = "<cmd>Gitsigns blame_line<CR>"; options.desc = "Git blame (line popup)"; }
      { mode = "n"; key = "<leader>gg"; action = "<cmd>Neogit<CR>"; options.desc = "Neogit"; }
      # normal mode only, so operator-pending cgn/dgn still work
      { mode = "n"; key = "gn"; action = "<cmd>bnext<CR>"; options.desc = "Next buffer"; }
      { mode = "n"; key = "gp"; action = "<cmd>bprevious<CR>"; options.desc = "Previous buffer"; }
      { mode = "n"; key = "<leader>e"; action = "<cmd>FileTree<CR>"; options.desc = "Toggle file tree"; }
      { mode = "n"; key = "<leader>bd"; action = "<cmd>bdelete<CR>"; options.desc = "Delete buffer"; }
      { mode = [ "n" "x" ]; key = "<leader>ca"; action.__raw = "vim.lsp.buf.code_action"; options.desc = "LSP code action"; }
      { mode = "n"; key = "yr"; action.__raw = "function() local r = vim.fn.expand('%') .. ':' .. vim.fn.line('.'); vim.fn.setreg('+', r); print(r) end"; options.desc = "Yank file:line ref"; }
    ];
    # REPL in a right split; quarto sends ```python fences here, and in .py buffers
    # <leader>sb sends the `# %%` block under the cursor
    plugins.iron = {
      enable = true;
      settings = {
        config = {
          scratch_repl = true;
          repl_open_cmd.__raw = ''require("iron.view").right("40%")'';
          repl_definition.python = {
            # runs per REPL start, so it picks up the uv project / nix shell nvim was opened in
            command.__raw = ''
              function()
                if vim.fn.executable("uv") == 1 and vim.fs.root(0, "uv.lock") then
                  return { "uv", "run", "--with", "ipython", "ipython", "--no-autoindent" }
                elseif vim.fn.executable("ipython") == 1 then
                  return { "ipython", "--no-autoindent" }
                end
                return { "python3" }
              end
            '';
            format.__raw = ''require("iron.fts.common").bracketed_paste_python'';
            block_dividers = [ "# %%" "#%%" ];
          };
        };
        keymaps = {
          toggle_repl = "<leader>sr";
          restart_repl = "<leader>sR";
          send_motion = "<leader>sc";
          visual_send = "<leader>sc";
          send_line = "<leader>sl";
          send_code_block = "<leader>sb";
          send_code_block_and_move = "<leader>sn";
          send_file = "<leader>sf";
          interrupt = "<leader>si";
          clear = "<leader>sx";
          exit = "<leader>sq";
        };
      };
    };
    # notebooks authored as plain .md with ```python fences: quarto's runner sends fences to iron,
    # otter gives LSP inside them
    plugins.otter.enable = true;
    plugins.quarto = {
      enable = true;
      settings = {
        # "curly" would only match quarto-style ```{python} fences
        lspFeatures.chunks = "all";
        # nixvim's enum lags quarto, which supports "iron"
        codeRunner = { enabled = true; default_method.__raw = ''"iron"''; };
      };
    };
    # HTTP client for .http files, run requests with :Rest run
    plugins.rest.enable = true;
    # its tree-sitter-http rock has no upstream license, so nixpkgs marks it unfree;
    # nixvim's own pkgs doesn't inherit the global allowUnfree
    nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "tree-sitter-http";
    autoCmd = [
      {
        # buffer-local so it doesn't shadow quarto's <leader>r* maps in markdown
        event = "FileType";
        pattern = "http";
        callback.__raw = ''
          function(args)
            vim.keymap.set("n", "<leader>rr", "<cmd>Rest run<CR>", { buffer = args.buf, desc = "Run request" })
            vim.keymap.set("n", "<leader>rl", "<cmd>Rest logs<CR>", { buffer = args.buf, desc = "Rest logs" })
          end
        '';
      }
      {
        # quarto only self-activates on .qmd; scope to buffers with real files so hover/doc floats aren't touched
        event = "FileType";
        pattern = "markdown";
        callback.__raw = ''
          function(args)
            if vim.bo[args.buf].buftype ~= "" then return end
            require("quarto").activate()
            local runner = require("quarto.runner")
            local map = function(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = args.buf, desc = desc }) end
            map("<leader>rc", runner.run_cell, "Run code block")
            map("<leader>ra", runner.run_above, "Run code blocks above")
            map("<leader>rA", runner.run_all, "Run all code blocks")
          end
        '';
      }
      {
        # json tags via gomodifytags; normal = struct under cursor, visual = selected fields
        event = "FileType";
        pattern = "go";
        callback.__raw = ''
          function(args)
            local function add_json_tags(first, last)
              local buf = args.buf
              local file = vim.api.nvim_buf_get_name(buf)
              if file == "" then file = "unnamed.go" end
              local src = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
              local cmd = { "gomodifytags", "-file", file, "-modified", "-format", "source",
                "-add-tags", "json", "-transform", "snakecase" }
              if first then
                vim.list_extend(cmd, { "-line", first .. "," .. last })
              else
                -- 0-based byte offset of cursor
                vim.list_extend(cmd, { "-offset", tostring(vim.fn.line2byte(vim.fn.line(".")) + vim.fn.col(".") - 2) })
              end
              -- -modified reads the unsaved buffer as an archive: name, byte size, contents
              local res = vim.system(cmd, { stdin = file .. "\n" .. #src .. "\n" .. src }):wait()
              if res.code ~= 0 then
                vim.notify(vim.trim(res.stderr), vim.log.levels.ERROR)
                return
              end
              local lines = vim.split(res.stdout, "\n")
              if lines[#lines] == "" then table.remove(lines) end
              local view = vim.fn.winsaveview()
              vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
              vim.fn.winrestview(view)
            end
            vim.keymap.set("n", "<leader>tj", function() add_json_tags() end,
              { buffer = args.buf, desc = "Add json tags (struct)" })
            vim.keymap.set("x", "<leader>tj", function()
              local a, b = vim.fn.line("v"), vim.fn.line(".")
              vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
              add_json_tags(math.min(a, b), math.max(a, b))
            end, { buffer = args.buf, desc = "Add json tags (selected fields)" })
          end
        '';
      }
    ];
    extraPackages = [ pkgs.gomodifytags ];
    plugins.lspconfig.enable = true;
    plugins.blink-cmp = {
      enable = true;
      settings = {
        keymap = {
          preset = "enter";
          "<Tab>" = [ "select_next" "snippet_forward" "fallback" ];
          "<S-Tab>" = [ "select_prev" "snippet_backward" "fallback" ];
        };
        completion = {
          menu.draw.columns = [
            { __unkeyed-1 = "label"; __unkeyed-2 = "label_description"; gap = 1; }
            [ "kind" ]
          ];
          documentation = { auto_show = true; auto_show_delay_ms = 200; };
        };
        signature.enabled = true;
        sources.default = [ "lsp" "path" "snippets" "buffer" ];
      };
    };

    lsp.servers = {
      # TS 7 native LSP; ts_ls needs tsserver.js, which TS 7 no longer ships
      tsc.enable = true;
      gopls.enable = true;
      rust_analyzer.enable = true;
      cssls.enable = true;
      # reads DATABASE_URL itself (set per project via direnv)
      postgres_lsp = {
        enable = true;
        # default requires postgres-language-server.jsonc; attach in any project instead
        config.root_markers = [ "postgres-language-server.jsonc" ".envrc" ".git" ];
        config.workspace_required = false;
      };
      nixd.enable = true;
      ty.enable = true;
      # also formats .svelte via its bundled prettier-plugin-svelte (conform's lsp_format fallback),
      # so projects without the plugin installed still format
      # svelte.enable = true;
    };
    # buffer-local on LspAttach, so plain gd/gD still work without a server
    lsp.keymaps = [
      { key = "gd"; lspBufAction = "definition"; options.desc = "Go to definition"; }
      { key = "gD"; lspBufAction = "declaration"; options.desc = "Go to declaration"; }
    ];

    plugins.conform-nvim = {
      enable = true;
      # adds formatter packages to nvim's PATH only, not home.packages
      autoInstall.enable = true;
      # use rustup's rustfmt so it matches the project's toolchain/edition
      autoInstall.overrides.rustfmt = null;
      settings = {
        formatters_by_ft = {
          go = [ "goimports" ];
          rust = [ "rustfmt" ];
          javascript = [ "prettierd" ];
          javascriptreact = [ "prettierd" ];
          typescript = [ "prettierd" ];
          typescriptreact = [ "prettierd" ];
          json = [ "prettierd" ];
          # nixd's LSP formatting shells out to nixfmt, missing from PATH -> error + hit-enter on :w
          nix = [ "nixfmt" ];
        };
        # filetypes without a formatter above fall back to LSP formatting
        format_on_save = { timeout_ms = 500; lsp_format = "fallback"; };
      };
    };

    # tab row in tabline, buffer list in winbar; replaces mini.tabline
    # no '' in Lua below: it would end the Nix string
    extraConfigLua = ''
      require("filetree").setup()

      -- buffer list lives in each window's winbar, below the tab row
      function _G.BufWinbar()
        local parts = {}
        -- winbar is drawn for every window; %! sets statusline_winid to the one being drawn
        local cur = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          if vim.bo[buf].buflisted then
            local name = vim.api.nvim_buf_get_name(buf)
            -- relative to cwd, falls back to ~/... for files outside it; fnamemodify("") would yield cwd
            name = name == "" and "[No Name]" or vim.fn.fnamemodify(name, ":~:.")
            if vim.bo[buf].modified then name = name .. " +" end
            local hl = buf == cur and "%#TabLineSel#" or "%#TabLine#"
            -- %N@fn@ makes label clickable, passes buf as minwid; %% escapes % in names
            table.insert(parts, hl .. "%" .. buf .. "@v:lua.BufWinbarClick@ " .. name:gsub("%%", "%%%%") .. " %T")
          end
        end
        return table.concat(parts) .. "%#TabLineFill#"
      end

      function _G.BufWinbarClick(buf)
        -- open in the clicked window, not whichever one has focus
        local win = vim.fn.getmousepos().winid
        vim.api.nvim_set_current_win(win)
        vim.api.nvim_win_set_buf(win, buf)
      end

      -- file windows only (keeps filetree, neogit, REPL and floats free of the buffer list),
      -- and only once 2+ buffers are listed; an empty local winbar hides the row
      local function sync_winbars()
        local listed = #vim.tbl_filter(function(b) return vim.bo[b].buflisted end, vim.api.nvim_list_bufs())
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          if vim.api.nvim_win_get_config(win).relative == "" then
            local file = vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
            local value = (file and listed >= 2) and "%!v:lua.BufWinbar()" or ""
            vim.api.nvim_set_option_value("winbar", value, { scope = "local", win = win })
          end
        end
      end
      vim.api.nvim_create_autocmd("BufWinEnter", { callback = sync_winbars })
      -- BufDelete fires while the buffer is still listed, so recount after it; redraw because
      -- only the focused window's winbar refreshes on its own
      vim.api.nvim_create_autocmd({ "BufAdd", "BufDelete", "BufModifiedSet", "BufFilePost" }, {
        callback = function() vim.schedule(function() sync_winbars(); vim.cmd("redrawstatus!") end) end,
      })

      -- tab pages, labelled by their focused window's file
      function _G.TabTabline()
        local parts = {}
        local cur = vim.api.nvim_get_current_tabpage()
        for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
          local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(vim.api.nvim_tabpage_get_win(tab)))
          name = name == "" and "[No Name]" or vim.fn.fnamemodify(name, ":t")
          local hl = tab == cur and "%#TabLineSel#" or "%#TabLine#"
          -- %NT makes label switch to tab N on click
          table.insert(parts, hl .. "%" .. i .. "T " .. i .. ":" .. name:gsub("%%", "%%%%") .. " %T")
        end
        -- %= pushes cwd to the right corner
        local cwd = vim.fn.fnamemodify(vim.fn.getcwd(), ":~"):gsub("%%", "%%%%")
        return table.concat(parts) .. "%#TabLineFill#%=%#TabLine# " .. cwd .. " "
      end

      -- only with 2+ tab pages
      vim.o.showtabline = 1
      vim.o.tabline = "%!v:lua.TabTabline()"

      -- no statusline, so the ruler (right side of cmdline) shows buffer diagnostic counts
      function _G.DiagCounts()
        local count = vim.diagnostic.count(0)
        local s = vim.diagnostic.severity
        local parts = {}
        for _, item in ipairs({ { s.ERROR, "E", "DiagnosticError" }, { s.WARN, "W", "DiagnosticWarn" }, { s.HINT, "H", "DiagnosticHint" } }) do
          local n = count[item[1]]
          if n then table.insert(parts, "%#" .. item[3] .. "#" .. item[2] .. ":" .. n) end
        end
        return table.concat(parts, " ")
      end
      vim.o.ruler = true
      -- wide ruler shares the cmdline row; truncate long ":w" file messages instead of wrapping into hit-enter
      vim.opt.shortmess:append("t")
      -- %40( widens the ruler from its default 18 cols, %{%...%} lets the result carry highlights
      -- %l,%c%V is the default ruler position (%V adds virtual col when it differs, e.g. tabs)
      vim.o.rulerformat = "%40(%=%{%v:lua.DiagCounts()%}%*       %l,%c%V%)"
      -- async LSP results arrive without a cursor move, force the ruler to re-evaluate
      vim.api.nvim_create_autocmd("DiagnosticChanged", { callback = function() vim.cmd.redrawstatus() end })
    '';
  };
}
