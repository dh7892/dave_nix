{
  config,
  pkgs,
  pkgs-unstable,
  davim,
  claude-code,
  fenix,
  obsidible,
  mySystem,
  private,
  lib,
  ...
}:
    let
      # ============================================================
      # WRAPPED PACKAGES — BEGIN
      #
      # Every derivation between the BEGIN and END markers is manually
      # pinned (version + hash) and therefore needs periodic updates.
      # The `danix-update` helper launches an agent that reads this
      # region, detects the fetcher used by each `src = ...`, and bumps
      # `version`/`rev` plus the corresponding hash.
      #
      # To add a new manually-pinned package: define it inside this
      # region and prefix it with a `# update-source:` comment that
      # tells the agent where to look for the latest version. Anything
      # outside this region is considered out of scope for the updater.
      # ============================================================

      # update-source: github-release anomalyco/opencode (asset: opencode-darwin-arm64.zip)
      opencode-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "opencode";
        version = "1.14.41";

        src = pkgs.fetchurl {
          url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
          sha256 = "1lpynsifkry1x3va5dbvd99wl9i3z7iqmivyncw6by8w7xd0lmkr";
        };

        nativeBuildInputs = [ pkgs.unzip ];

        unpackPhase = ''
          unzip $src
        '';

        installPhase = ''
          mkdir -p $out/bin
          cp opencode $out/bin/
          chmod +x $out/bin/opencode
        '';

        meta = with lib; {
          description = "OpenCode AI coding agent";
          homepage = "https://opencode.ai/";
          platforms = platforms.darwin;
        };
    };

      # update-source: github-release badlogic/pi-mono (asset: pi-darwin-arm64.tar.gz)
      pi-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "pi-coding-agent";
        version = "0.74.0";

        src = pkgs.fetchurl {
          url = "https://github.com/badlogic/pi-mono/releases/download/v${version}/pi-darwin-arm64.tar.gz";
          sha256 = "042yn7c7fk7i87fiwrp6gxpk292h05bhq90j8diqbaf64fc1fqrh";
        };

        unpackPhase = ''
          tar -xzf $src
        '';

        installPhase = ''
          # Install everything into lib/ so the Bun binary can find package.json,
          # wasm files, themes, and export-html assets relative to itself.
          mkdir -p $out/lib/pi-coding-agent $out/bin
          cp -r pi/. $out/lib/pi-coding-agent/
          chmod +x $out/lib/pi-coding-agent/pi
          ln -s $out/lib/pi-coding-agent/pi $out/bin/pi
        '';

        meta = with lib; {
          description = "Pi — minimal terminal coding agent with TUI";
          homepage = "https://github.com/badlogic/pi-mono";
          platforms = platforms.darwin;
        };
    };

      # update-source: github-release steipete/mcporter (asset: mcporter-macos-arm64-v${version}.tar.gz)
      # The release ships a single Mach-O arm64 binary inside the tarball.
      # Used by the Pi `mcp` extension (modules/home-manager/dotfiles/pi/extensions/mcp.ts)
      # as a one-shot CLI bridge to MCP servers — keeps Pi's system prompt small.
      mcporter-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "mcporter";
        version = "0.10.1";

        src = pkgs.fetchurl {
          url = "https://github.com/steipete/mcporter/releases/download/v${version}/mcporter-macos-arm64-v${version}.tar.gz";
          sha256 = "07qfkqcminc14g9a2sh7v43wgy0w9xbs6hvda163r8fbs2giwi8p";
        };

        dontUnpack = true;

        installPhase = ''
          mkdir -p $out/bin
          tar -xzf $src -C $out/bin
          chmod +x $out/bin/mcporter
        '';

        meta = with lib; {
          description = "MCP CLI bridge — list/call MCP server tools as one-shot commands";
          homepage = "https://github.com/steipete/mcporter";
          platforms = platforms.darwin;
        };
      };

      # update-source: github-tag tmux-plugins/tpm (rev pinned to a release tag)
      tpm = pkgs.fetchFromGitHub {
        owner = "tmux-plugins";
        repo = "tpm";
        rev = "v3.1.0";
        sha256 = "18i499hhxly1r2bnqp9wssh0p1v391cxf10aydxaa7mdmrd3vqh9";
      };

      # update-source: skip
      # whisper.cpp speech-recognition model used by the voice-dictation
      # Pi extension (see dotfiles/pi/extensions/voice.ts). The
      # `base.en` English model (~142 MB) is the sweet spot for short
      # push-to-talk utterances on Apple Silicon. Upstream essentially
      # never re-publishes these blobs, so this is intentionally pinned
      # forever; `danix-update` skips entries marked `update-source: skip`.
      # If you want a different size (tiny.en / small.en / medium.en /
      # large), edit the URL and refresh the hash by hand.
      whisperModel = pkgs.fetchurl {
        url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin";
        hash = "sha256-oDd5yG3zMjB19eeWyyzlAp8A7Ihp7uP9+4l6/jbG0AI=";
      };

      # update-source: pypi rmc
      # Note: rmc 0.3.0 pins rmscene >=0.6.0,<0.7.0 but works fine with 0.5.0;
      # if a future release relaxes this, the `pythonRelaxDeps` line may be
      # removable — flag for human review rather than editing it automatically.
      rmc = pkgs.python3Packages.buildPythonApplication {
        pname = "rmc";
        version = "0.3.0";
        format = "pyproject";
        src = pkgs.fetchPypi {
          pname = "rmc";
          version = "0.3.0";
          hash = "sha256-V6/hTVZpQIW2o4KqK5O3uG6yHpPnILFqgpkKoNZRPcs=";
        };
        build-system = [ pkgs.python3Packages.poetry-core ];
        dependencies = with pkgs.python3Packages; [ click rmscene ];
        pythonRelaxDeps = [ "rmscene" ];
      };

      # ============================================================
      # WRAPPED PACKAGES — END
      # ============================================================

      # pi-fanout — fan out task .md files to parallel `pi` sessions,
      # each in its own git worktree and Zellij tab. See
      # plan/tasks/pending/TASK-001-pi-fanout.md for the design.
      # NOT a danix-* helper: it's repo-agnostic and might travel.
      pi-fanout = pkgs.writeShellApplication {
        name = "pi-fanout";
        runtimeInputs = with pkgs; [ git gum zellij coreutils gnused gnugrep findutils pi-pkg ];
        text = builtins.readFile ./dotfiles/pi-fanout.sh;
      };

      tmuxConfig = builtins.readFile ./dotfiles/tmux.conf;
      myDavim = davim.packages.${mySystem}.default;
      claudeCodePkg = claude-code.packages.${mySystem}.default;
      obsidiblePkg = obsidible.packages.${mySystem}.default;

      # Complete stable Rust toolchain via fenix
      rustToolchain = fenix.packages.${mySystem}.stable.withComponents [
        "cargo"
        "clippy"
        "rustc"
        "rustfmt"
        "rust-analyzer"
      ];

      myPackages = [ pi-fanout ] ++ (with pkgs; [
        # General tools
        # NOTE: aerospace and raycast used to live here, but on macOS
        # nix-managed .app bundles don't get registered with Launch
        # Services, so Spotlight / cmd-space / login items don't work.
        # They're now installed declaratively as Homebrew casks in
        # modules/darwin/default.nix.
        awscli2
        bacon
        zellij
        curl
        dbeaver-bin
        difftastic
        fd
        gimp
        git
        gh
        glow
        gum
        httpie
        imagemagick
        inkscape
        lazygit
        less
        libiconv
        lldb_18
        nushell
        # raycast — see note above; now a homebrew cask.
        ripgrep
        ast-grep
        rmc
        spotify
        typst
        yazi
        # Document tools
        librsvg
        poppler_utils
        pkgs-unstable.rmapi
        # Python tooling (pyenv managed via programs.pyenv)
        # Rust toolchain (stable, via fenix)
        rustToolchain
        # Voice dictation (TASK-011): whisper.cpp for local transcription
        # and sox for microphone capture. Used by the Pi extension at
        # dotfiles/pi/extensions/voice.ts.
        whisper-cpp
        sox
        # Node.js for Pi packages installed from npm (e.g. whatsapp-pi,
        # TASK-008). Pinned to current LTS — several Pi-ecosystem
        # packages require Node ≥ 20. This must come from Nix so it
        # shadows any stale /usr/local/bin/node left over from old
        # nodejs.org installers.
        nodejs_22
      ]);
    in
    {
  imports = [
    ./pi.nix
  ];
  home = {
    stateVersion = "25.05";
      packages = myPackages ++ [myDavim opencode-pkg obsidiblePkg pi-pkg mcporter-pkg];
    sessionVariables = {
      PAGER = "less";
      EDITOR = "nvim";
      # Location of the Obsidian vault. Exported so agentic helpers
      # (Pi, danix-add, etc.) can find the vault without hard-coding
      # a path. Update here if the vault ever moves.
      OBSIDIAN_VAULT = "${config.home.homeDirectory}/Documents/obsidian";
    };
    sessionPath = [
      "$HOME/go/bin"
      "$HOME/.npm-global/bin"
    ];
    file.".tmux/plugins/tpm" = {
      source = "${tpm}";
      recursive = true;
    };
    file.".secrets.template".source = ./dotfiles/secrets;
    # whisper.cpp model for voice dictation (TASK-011). Symlinked to a
    # stable path under $HOME so the Pi extension can find it without
    # hard-coding a /nix/store path.
    file.".local/share/whisper-models/ggml-base.en.bin".source = whisperModel;
    # zellij.kdl is templated: `@HOME@` is replaced with the user's home dir
    # because zellij's `Run` action doesn't expand ~ or $HOME at runtime.
    file.".config/zellij/config.kdl".text =
      builtins.replaceStrings
        [ "@HOME@" ]
        [ config.home.homeDirectory ]
        (builtins.readFile ./dotfiles/zellij.kdl);
    file.".config/zellij/cheatsheet.txt".source = ./dotfiles/zellij-cheatsheet.txt;
    file.".config/karabiner/karabiner.json" = {
      source = ./dotfiles/karabiner/karabiner.json;
      force = true;
    };
    file.".aerospace.toml".source = ./dotfiles/aerospace.toml;
    file.".config/dave_nix/nix-update-wrapped-prompt.md".source = ./dotfiles/nix-update-wrapped-prompt.md;
    file.".config/dave_nix/danix-add-prompt.md".source = ./dotfiles/danix-add-prompt.md;
    file.".config/dave_nix/danix-ask-prompt.md".source = ./dotfiles/danix-ask-prompt.md;
    file.".config/dave_nix/danix-vim-prompt.md".source = ./dotfiles/danix-vim-prompt.md;
    file.".config/dave_nix/danix-pi-prompt.md".source = ./dotfiles/danix-pi-prompt.md;
    # Plain-text 1Password account shorthand, written from `private.opAccount`,
    # so non-interactive shells (e.g. the `_nixupdate_wrapped_run` worker) can
    # read it without going through zsh aliases.
    file.".config/dave_nix/op-account".text = private.opAccount + "\n";
    # Absolute path to this repo's local clone. Read by shell helpers
    # (e.g. `_nixupdate_wrapped_run` in zshrc) that need to cd into
    # the repo without hardcoding the path.
    file.".config/dave_nix/repo-path".text = private.repoPath + "\n";
  };
  programs = {
    atuin = {
      enable = true;
      enableZshIntegration = true;
    };
    pyenv = {
      enable = true;
      enableZshIntegration = true;
    };
    nushell = {
      enable = true;
      configFile.source = ./dotfiles/config.nu;
      envFile.source = ./dotfiles/env.nu;
    };
    tmux = {
      enable = true;
      plugins = with pkgs; [
        tmuxPlugins.better-mouse-mode
        tmuxPlugins.power-theme
      ];
      baseIndex = 1;
      extraConfig = ''
        ${tmuxConfig}
        set-option -g default-command "${pkgs.zsh}/bin/zsh"
      '';
    };
    bat.enable = true;
    bat.config.theme = "TwoDark";
    fzf.enable = true;
    fzf.enableZshIntegration = true;
    eza.enable = true;
    git = {
      enable = true;
      userName = private.fullName;
      userEmail = private.email;
      aliases = {
        hist = ''!git --no-pager log --pretty=format:"%h %ad | %s%d [%an]" --graph --date=short'';
        co = "checkout";
      };
      extraConfig = {
        push.autoSetupRemote = true;
        rerere.enabled = true;
      };
    };
    ssh = {
      enable = true;
      # Per-machine SSH *keys* are generated by hand outside Nix (see
      # README "Post-Setup"). This block just configures the client:
      # use the macOS keychain, auto-add the GitHub identity to the
      # agent on first use, and point at the conventional key path.
      # The IdentityFile doesn't have to exist at evaluation time;
      # ssh only reads it when actually connecting.
      matchBlocks."github.com" = {
        identityFile = "~/.ssh/id_ed25519_github";
        extraOptions = {
          AddKeysToAgent = "yes";
          UseKeychain = "yes";
        };
      };
    };
    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      shellAliases = {
        ls = "ls --color=auto -F";
        lg = "lazygit";
        # The real implementations of `danix-switch`, `danix-up`, `danix-update`,
        # `danix-add`, and the `danix` launcher itself live as functions in
        # dotfiles/zshrc. The shell aliases below are short-lived deprecation
        # shims for the old `nix*` names; remove after a transition period.
        nixswitch = "echo '(deprecated: use danix-switch)' >&2; danix-switch";
        nixup = "echo '(deprecated: use danix-up)' >&2; danix-up";
        nixupdate-wrapped = "echo '(deprecated: use danix-update)' >&2; danix-update";
        vi = "nvim";
        # API-key-bearing tools are wrapped with `op run` so the key is pulled
        # fresh from 1Password each invocation; nothing sensitive lands on disk.
        # Requires the 1Password desktop app installed and CLI integration enabled.
        opencode = "op run --account=${private.opAccount} --env-file ~/.secrets.template --no-masking -- opencode";
        pi = "op run --account=${private.opAccount} --env-file ~/.secrets.template --no-masking -- pi";
        # Wrap pi-fanout with the same 1Password env injection so the resolved
        # API keys land in pi-fanout's env once, then get propagated to each
        # spawned worker via a per-fanout env-dump tempfile (see
        # dotfiles/pi-fanout.sh). Without this wrap each worker would re-run
        # `op run` independently and trigger its own biometric prompt.
        pi-fanout = "op run --account=${private.opAccount} --env-file ~/.secrets.template --no-masking -- pi-fanout";
      };
      defaultKeymap = "viins";
      initContent = ''
        ${builtins.readFile ./dotfiles/zshrc}
      '';
    };
    starship.enable = true;
    starship.enableZshIntegration = true;

    kitty = {
      enable = true;
      font.name = "MesloLGS Nerd Font Mono";
      font.size = 12;
      settings = {
        shell = "${pkgs.zsh}/bin/zsh";
      };
    };
  };
}
