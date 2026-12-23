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
        version = "1.18.29";

        src = pkgs.fetchurl {
          url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
          sha256 = "0ip9k1vqymgya814p1g8brgp5cm6n4zz5mcdw61lln0c6rzlyxpy";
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

      # update-source: github-release earendil-works/pi (asset: pi-darwin-arm64.tar.gz)
      pi-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "pi-coding-agent";
        version = "1.4.0";

        src = pkgs.fetchurl {
          url = "https://github.com/earendil-works/pi/releases/download/v${version}/pi-darwin-arm64.tar.gz";
          sha256 = "sha256-edmXnXaipa23wo4n6bRGKZKMzQ3J+7aucheGC9Xovl0=";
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

      # update-source: github-release steipete/mcporter (asset: mcporter_${version}_darwin_arm64.tar.gz)
      # The release ships a single Mach-O arm64 binary inside the tarball.
      # Used by the Pi `mcp` extension (modules/home-manager/dotfiles/pi/extensions/mcp.ts)
      # as a one-shot CLI bridge to MCP servers — keeps Pi's system prompt small.
      mcporter-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "mcporter";
        version = "0.13.10";

        src = pkgs.fetchurl {
          url = "https://github.com/steipete/mcporter/releases/download/v${version}/mcporter_${version}_darwin_arm64.tar.gz";
          sha256 = "18jmas6c49zjbh5ig24ia82j12zi347px1mdqakrx0w7yzmzi43f";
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

      # update-source: github-release shortcut-cli/shortcut-cli (npm: @shortcut-cli/shortcut-cli)
      shortcut-cli-pkg = pkgs.buildNpmPackage rec {
        pname = "shortcut-cli";
        version = "5.0.0";

        src = pkgs.fetchurl {
          url = "https://registry.npmjs.org/@shortcut-cli/shortcut-cli/-/shortcut-cli-${version}.tgz";
          hash = "sha256-acPOX3dwC00pXu1QzTNx8jvAcFVoRXnZWIS6zybNvak=";
        };

        sourceRoot = ".";

        unpackPhase = ''
          mkdir -p source
          tar -xzf $src --strip-components=1 -C source
          cp -r source/. .
        '';

        # Generated via: prefetch-npm-deps package-lock.json
        # We supply our own package-lock.json wrapping the published tarball.
        npmDepsHash = "sha256-huOt+d9YVtcbCk/m1fwFtO1KbBvZcTEZIRpvrkT/JaM=";

        postPatch = ''
          cp ${./dotfiles/shortcut-cli-package-lock.json} package-lock.json
        '';

        dontNpmBuild = true;

        meta = with lib; {
          description = "Community CLI for Shortcut (formerly Clubhouse) project management";
          homepage = "https://github.com/shortcut-cli/shortcut-cli";
          license = licenses.mit;
          platforms = platforms.all;
        };
      };

      # update-source: npm ntn
      ntn-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "ntn";
        version = "0.23.2";

        src = pkgs.fetchurl {
          url = "https://registry.npmjs.org/ntn/-/ntn-${version}.tgz";
          sha256 = "06ynq5kyqsc7l5h1iglfg06g8mlnbyngddjy37h3df2ngwwsc1wh";
        };

        sourceRoot = ".";

        unpackPhase = ''
          mkdir -p source
          tar -xzf $src --strip-components=1 -C source
          cp -r source/. .
        '';

        installPhase = ''
          mkdir -p $out/bin
          cp dist/ntn-darwin-arm64/ntn $out/bin/ntn
          chmod +x $out/bin/ntn
        '';

        meta = with lib; {
          description = "Notion CLI";
          homepage = "https://github.com/max/ntn";
          license = licenses.mit;
          platforms = [ "aarch64-darwin" ];
        };
      };

      # update-source: github-release modem-dev/hunk (asset: hunkdiff-darwin-arm64.tar.gz)
      hunk-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "hunk";
        version = "0.21.1";

        src = pkgs.fetchurl {
          url = "https://github.com/modem-dev/hunk/releases/download/v${version}/hunkdiff-darwin-arm64.tar.gz";
          sha256 = "1fh133f8saaa5sx5pk1mln9mkh7dhvbj1np7dg55i0p6ycgqi3f7";
        };

        unpackPhase = ''
          tar -xzf $src
        '';

        installPhase = ''
          mkdir -p $out/bin $out/share/hunk
          cp hunkdiff-darwin-arm64/hunk $out/bin/hunk
          chmod +x $out/bin/hunk
          cp -r hunkdiff-darwin-arm64/skills $out/share/hunk/
          cp hunkdiff-darwin-arm64/metadata.json $out/share/hunk/
        '';

        meta = with lib; {
          description = "Review-first terminal diff viewer for agentic coders";
          homepage = "https://github.com/modem-dev/hunk";
          platforms = platforms.darwin;
        };
      };

      # update-source: github-release ogulcancelik/herdr (asset: herdr-macos-aarch64)
      herdr-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "herdr";
        version = "0.9.0";

        src = pkgs.fetchurl {
          url = "https://github.com/ogulcancelik/herdr/releases/download/v${version}/herdr-macos-aarch64";
          sha256 = "05zg386gfqrl3x112rzjvla9xqmqlq19z9l9qxcq0qkjk3q3vd9j";
        };

        dontUnpack = true;

        installPhase = ''
          mkdir -p $out/bin
          cp $src $out/bin/herdr
          chmod +x $out/bin/herdr
        '';

        meta = with lib; {
          description = "Agent multiplexer that lives in your terminal";
          homepage = "https://github.com/motionharvest/herdr";
          platforms = platforms.darwin;
        };
      };

      # update-source: github-release agavra/tuicr (asset: tuicr-${version}-aarch64-apple-darwin.tar.gz)
      tuicr-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "tuicr";
        version = "0.25.0";

        src = pkgs.fetchurl {
          url = "https://github.com/agavra/tuicr/releases/download/v${version}/tuicr-${version}-aarch64-apple-darwin.tar.gz";
          sha256 = "sha256-OnTOJC4ej3C/v5Dbiq9p2q8CSA5JJfgBOvEcVKBtmwc=";
        };

        sourceRoot = ".";

        unpackPhase = ''
          tar -xzf $src
        '';

        installPhase = ''
          mkdir -p $out/bin
          install -m 755 tuicr $out/bin/tuicr
        '';

        meta = with lib; {
          description = "Review AI-generated diffs like a GitHub pull request, right from your terminal";
          homepage = "https://github.com/agavra/tuicr";
          platforms = platforms.darwin;
        };
      };

      # update-source: pypi hl2-cli
      hl2-cli-pkg = pkgs.rustPlatform.buildRustPackage rec {
        pname = "hl2-cli";
        version = "1.0.0";

        src = pkgs.fetchurl {
          url = "https://crates.io/api/v1/crates/${pname}/${version}/download";
          sha256 = "07bf3s8rx8kqnil0pbrfmr6a6m5c4w10y9qa4diblqqjbw1ry5j9";
          name = "${pname}-${version}.tar.gz";
        };

        sourceRoot = "${pname}-${version}";

        cargoLock = {
          lockFile = ./hl2-cli-Cargo.lock;
        };

        postPatch = ''
          ln -sf ${./hl2-cli-Cargo.lock} Cargo.lock
        '';

        meta = with lib; {
          description = "A CLI tool for colourising / highlighting stdin with regex";
          homepage = "https://crates.io/crates/hl2-cli";
          platforms = platforms.darwin;
        };
      };

      # update-source: github-release kenn-io/agentsview (asset: agentsview_${version}_darwin_arm64.tar.gz)
      agentsview-pkg = pkgs.stdenv.mkDerivation rec {
        pname = "agentsview";
        version = "0.46.1";

        src = pkgs.fetchurl {
          url = "https://github.com/kenn-io/agentsview/releases/download/v${version}/agentsview_${version}_darwin_arm64.tar.gz";
          sha256 = "sha256-g82Ycqz1v1nnfBSVBEMeMX7tdFNxaaJ/SNcy22+UFBU=";
        };

        dontUnpack = true;

        installPhase = ''
          mkdir -p $out/bin
          tar -xzf $src -C $out/bin
          chmod +x $out/bin/agentsview
        '';

        meta = with lib; {
          description = "Local-first session analytics and token tracking for coding agents";
          homepage = "https://github.com/kenn-io/agentsview";
          platforms = platforms.darwin;
        };
      };

      # ============================================================
      # WRAPPED PACKAGES — END
      # ============================================================

      # Python with boto3 for the Bedrock OpenAI proxy
      pythonWithBoto3 = pkgs.python3.withPackages (ps: [ ps.boto3 ]);

      # pi-fanout — fan out task .md files to parallel `pi` sessions,
      # each in its own git worktree and Zellij tab. See
      # plan/tasks/pending/TASK-001-pi-fanout.md for the design.
      # NOT a danix-* helper: it's repo-agnostic and might travel.
      pi-fanout = pkgs.writeShellApplication {
        name = "pi-fanout";
        runtimeInputs = with pkgs; [ git gum coreutils gnused gnugrep findutils pi-pkg ];
        text = builtins.readFile ./dotfiles/pi-fanout.sh;
      };

      # xvpn — manage multiple concurrent OpenVPN tunnels.
      # Wraps `sudo openvpn` with start/stop/status/ensure commands.
      # Used by Pi skills (e.g. metabase) to auto-connect VPNs.
      xvpn = pkgs.writeShellApplication {
        name = "xvpn";
        runtimeInputs = with pkgs; [ openvpn coreutils gnugrep gnused ];
        text = builtins.readFile ./dotfiles/xvpn.sh;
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

      myPackages = [ pi-fanout xvpn ] ++ (with pkgs; [
        # General tools
        # NOTE: aerospace and raycast used to live here, but on macOS
        # nix-managed .app bundles don't get registered with Launch
        # Services, so Spotlight / cmd-space / login items don't work.
        # They're now installed declaratively as Homebrew casks in
        # modules/darwin/default.nix.
        awscli2
        bacon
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
        pv
        ripgrep
        ast-grep
        rmc
        spotify
        taskwarrior3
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
      packages = myPackages ++ [myDavim opencode-pkg obsidiblePkg pi-pkg mcporter-pkg shortcut-cli-pkg ntn-pkg hunk-pkg herdr-pkg tuicr-pkg hl2-cli-pkg agentsview-pkg];
    sessionVariables = {
      PAGER = "less";
      EDITOR = "nvim";
      # AgentsView: disable telemetry, skip update checks (Nix manages the binary)
      AGENTSVIEW_TELEMETRY_ENABLED = "0";
      DO_NOT_TRACK = "1";
      AGENTSVIEW_SKIP_UPDATE_CHECK = "1";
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

    # Karabiner config is managed by home.activation.karabinerConfig
    # (copies instead of symlinking so karabiner can write in-place).
    file.".aerospace.toml".source = ./dotfiles/aerospace.toml;
    file.".config/dave_nix/nix-update-wrapped-prompt.md".source = ./dotfiles/nix-update-wrapped-prompt.md;
    file.".config/dave_nix/danix-add-prompt.md".source = ./dotfiles/danix-add-prompt.md;
    file.".config/dave_nix/danix-ask-prompt.md".source = ./dotfiles/danix-ask-prompt.md;
    file.".config/dave_nix/danix-vim-prompt.md".source = ./dotfiles/danix-vim-prompt.md;
    file.".config/dave_nix/danix-pi-prompt.md".source = ./dotfiles/danix-pi-prompt.md;
    # Absolute path to this repo's local clone. Read by shell helpers
    # (e.g. `_nixupdate_wrapped_run` in zshrc) that need to cd into
    # the repo without hardcoding the path.
    file.".config/dave_nix/repo-path".text = private.repoPath + "\n";

    # AgentsView launchd agent — keeps the daemon running for session
    # sync and the web UI. The daemon self-manages idle shutdown;
    # KeepAlive just ensures it restarts if it exits unexpectedly.
    file."Library/LaunchAgents/io.agentsview.daemon.plist".text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>Label</key>
        <string>io.agentsview.daemon</string>
        <key>ProgramArguments</key>
        <array>
          <string>${agentsview-pkg}/bin/agentsview</string>
          <string>serve</string>
          <string>--no-browser</string>
          <string>--port</string>
          <string>18080</string>
        </array>
        <key>EnvironmentVariables</key>
        <dict>
          <key>AGENTSVIEW_TELEMETRY_ENABLED</key>
          <string>0</string>
          <key>DO_NOT_TRACK</key>
          <string>1</string>
          <key>AGENTSVIEW_SKIP_UPDATE_CHECK</key>
          <string>1</string>
          <key>HOME</key>
          <string>/Users/${private.username}</string>
        </dict>
        <key>RunAtLoad</key>
        <true/>
        <key>KeepAlive</key>
        <dict>
          <key>SuccessfulExit</key>
          <false/>
        </dict>
        <key>StandardOutPath</key>
        <string>/Users/${private.username}/.agentsview/launchd-stdout.log</string>
        <key>StandardErrorPath</key>
        <string>/Users/${private.username}/.agentsview/launchd-stderr.log</string>
      </dict>
      </plist>
    '';

    # Bedrock OpenAI proxy — translates OpenAI /chat/completions
    # requests to Bedrock Converse API. Used by agentsview insights.
    file."Library/LaunchAgents/io.bedrock-openai-proxy.plist".text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>Label</key>
        <string>io.bedrock-openai-proxy</string>
        <key>ProgramArguments</key>
        <array>
          <string>${pythonWithBoto3}/bin/python3</string>
          <string>${./dotfiles/bedrock-openai-proxy.py}</string>
        </array>
        <key>EnvironmentVariables</key>
        <dict>
          <key>HOME</key>
          <string>/Users/${private.username}</string>
          <key>BEDROCK_PROXY_REGION</key>
          <string>eu-west-1</string>
          <key>BEDROCK_PROXY_MODEL</key>
          <string>eu.anthropic.claude-sonnet-4-6</string>
          <key>BEDROCK_PROXY_PORT</key>
          <string>18081</string>
        </dict>
        <key>RunAtLoad</key>
        <true/>
        <key>KeepAlive</key>
        <dict>
          <key>SuccessfulExit</key>
          <false/>
        </dict>
        <key>StandardOutPath</key>
        <string>/Users/${private.username}/.agentsview/bedrock-proxy-stdout.log</string>
        <key>StandardErrorPath</key>
        <string>/Users/${private.username}/.agentsview/bedrock-proxy-stderr.log</string>
      </dict>
      </plist>
    '';
  };
  programs = {
    direnv = {
      enable = true;
      enableZshIntegration = true;
      nix-direnv.enable = true;
    };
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
        # Difftastic aliases
        dl = "-c diff.external=difft log -p --ext-diff";
        ds = "-c diff.external=difft show --ext-diff";
        dft = "-c diff.external=difft diff";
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
        # Pi and related tools expect API keys in the environment.
        # On this machine credentials are managed manually (env vars set
        # outside of 1Password). No `op run` wrapper needed.
        opencode = "opencode";
        pi = "pi";
        pi-fanout = "pi-fanout";
        agentsview-ui = "open http://127.0.0.1:18080";
        agentsview-restart = "launchctl unload ~/Library/LaunchAgents/io.agentsview.daemon.plist 2>/dev/null; sleep 1; launchctl load ~/Library/LaunchAgents/io.agentsview.daemon.plist";
        caps-off = "hidutil property --matching keyboard --set '{\"HIDCapsLockState\":0}'";
      };
      defaultKeymap = "viins";
      initContent = ''
        ${builtins.readFile ./dotfiles/zshrc}
      '';
    };
    starship.enable = true;
    starship.enableZshIntegration = true;
    starship.settings = {
      nix_shell = {
        format = "[$name]($style) ";
        style = "bold blue";
      };
    };

    kitty = {
      enable = true;
      # Use the Homebrew-installed Kitty (declared in darwin/default.nix)
      # so that macOS Launch Services, Spotlight, and AeroSpace can see
      # it. The Nix store path is invisible to those after Mosyle MDM.
      package = pkgs.emptyDirectory;
      font.name = "MesloLGS Nerd Font Mono";
      font.size = 12;
      settings = {
        shell = "${pkgs.zsh}/bin/zsh";
      };
    };
  };

  # Karabiner-Elements: copy (not symlink) the config file so
  # karabiner can modify it in-place. Newer versions refuse to work
  # when the file is a read-only nix-store symlink.
  home.activation.karabinerConfig =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      KARA_DIR="$HOME/.config/karabiner"
      KARA_SRC="${./dotfiles/karabiner/karabiner.json}"
      KARA_DST="$KARA_DIR/karabiner.json"

      $DRY_RUN_CMD mkdir -p "$KARA_DIR"

      # Remove any stale symlink left by a previous home-manager generation
      if [ -L "$KARA_DST" ]; then
        $DRY_RUN_CMD rm "$KARA_DST"
      fi

      # Only overwrite if the nix-managed source is newer than what's on disk
      # (karabiner may have written its own changes at runtime).
      if [ ! -f "$KARA_DST" ] || ! diff -q "$KARA_SRC" "$KARA_DST" >/dev/null 2>&1; then
        $DRY_RUN_CMD cp "$KARA_SRC" "$KARA_DST"
        $DRY_RUN_CMD chmod 600 "$KARA_DST"
      fi
    '';

  # AgentsView config: merge [insights] into config.toml without
  # clobbering auto-generated keys (auth_token, cursor_secret, etc.).
  # TOML doesn't have a jq-like merge tool, so we check-and-append.
  home.activation.agentsviewInsights =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      AV_DIR="$HOME/.agentsview"
      AV_CONFIG="$AV_DIR/config.toml"

      $DRY_RUN_CMD mkdir -p "$AV_DIR"

      # Ensure config file exists
      if [ ! -f "$AV_CONFIG" ]; then
        $DRY_RUN_CMD touch "$AV_CONFIG"
      fi

      # Add or update [insights] section
      if grep -q '^\[insights\]' "$AV_CONFIG" 2>/dev/null; then
        # Remove existing [insights] section (up to next section or EOF)
        $DRY_RUN_CMD ${pkgs.gnused}/bin/sed -i '/^\[insights\]/,/^\[/{/^\[insights\]/d;/^\[/!d}' "$AV_CONFIG"
      fi

      $DRY_RUN_CMD cat >> "$AV_CONFIG" << 'INSIGHTS'

[insights]
endpoint = "http://127.0.0.1:18081/v1"
model = "eu.anthropic.claude-sonnet-4-6"
INSIGHTS
    '';
}
