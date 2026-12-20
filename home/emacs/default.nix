# emacs packages; the config itself is literate, see config.org
{ config, pkgs, ... }:
let
  # tangled at build time, so startup doesn't pay for org-babel
  configEl = pkgs.runCommand "emacs-config.el" { } ''
    cp ${pkgs.replaceVars ./config.org {
      nixd = "${pkgs.nixd}/bin/nixd";
      gopls = "${pkgs.gopls}/bin/gopls";
      rustAnalyzer = "${pkgs.rust-analyzer}/bin/rust-analyzer";
      clangd = "${pkgs.clang-tools}/bin/clangd";
      pandoc = "${pkgs.pandoc}/bin/pandoc";
      claudeAgentAcp = "${pkgs.claude-agent-acp}/bin/claude-agent-acp";
      direnv = "${config.programs.direnv.package}/bin/direnv";
    }} config.org
    ${config.programs.emacs.package}/bin/emacs --batch -l org \
      --eval '(org-babel-tangle-file "config.org" "config.el" "emacs-lisp")'
    mv config.el $out
  '';
in {
  programs.emacs = {
    enable = true;
    extraPackages = epkgs: with epkgs; [
      magit
      dirvish
      agent-shell
      evil
      evil-collection
      evil-ghostel
      ef-themes
      ghostel
      nyan-mode
      doom-modeline
      indent-bars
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
      (load "${configEl}" nil t)
    '';
  };
}
