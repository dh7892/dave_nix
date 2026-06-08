{username, pkgs, ...}:
  {

  system.primaryUser = username;

  users.users.${username} = {
    name = username;
    home = "/Users/${username}";
  };
  # Here go the darwin preferences and config items
  programs.zsh.enable = true;
  
  # Enable Touch ID for sudo authentication
  security.pam.services.sudo_local.touchIdAuth = true;
  security.pam.services.sudo_local.reattach = true;
  environment = {
    systemPackages = with pkgs; [
      coreutils
      pam-reattach
    ];
    shells = [pkgs.bash pkgs.zsh ];
    systemPath = ["/opt/homebrew/bin"];
    pathsToLink = ["/Applications"];
  };



  nix.extraOptions = ''
    experimental-features = nix-command flakes
  '';

  fonts.packages = [ pkgs.nerd-fonts.meslo-lg ];

  system = {
    keyboard.enableKeyMapping = true;
    defaults = {
      finder._FXShowPosixPathInTitle = true;
      dock.autohide = true;
      NSGlobalDomain.AppleShowAllExtensions = true;
    };
    stateVersion = 4;
  };
  homebrew = {
    enable = true;
    # `caskArgs` was removed from nix-darwin's homebrew module; the
    # equivalent now lives in the user's HOMEBREW_CASK_OPTS or is
    # simply unnecessary on modern macOS.
    # caskArgs.no_quarantine = true;
    global.brewfile = true;
    # Keep brew-managed casks/brews up to date on every `danix-switch`.
    # Without this, nix-darwin only ensures they're installed, never upgraded,
    # which means casks like karabiner-elements drift behind upstream until
    # bumped by hand. Trade-off: rebuilds are slightly slower and any cask
    # can move under us on rebuild — acceptable for our small cask list.
    onActivation.upgrade = true;
    brews = [];
    casks = [
      # 1Password desktop app — needed so the `op` CLI can use
      # biometric unlock (Touch ID) for `op run`, rather than
      # prompting for an account password on every invocation.
      "1password"
      "1password-cli"
      "cmux"
      "karabiner-elements"
      # Raycast and AeroSpace live here (rather than in home-manager's
      # myPackages) because GUI .app bundles installed via nix on macOS
      # don't get picked up by Launch Services, Spotlight, login items,
      # or hotkey daemons. Installing via brew lands them in
      # /Applications/ where macOS expects them. The *decision* to
      # install them is still managed declaratively from this flake.
      "raycast"
      "nikitabobko/tap/aerospace"
      # Arc browser — GUI app, must be installed via brew so macOS
      # Launch Services / Spotlight pick it up.
      "arc"
      # Obsidian — markdown knowledge base / vault. GUI app, so
      # installed via brew (same reasoning as the other casks above).
      # The vault location is exposed as $OBSIDIAN_VAULT in
      # home-manager so agents can find it without hard-coding.
      "obsidian"
      # Contexts — Cmd-Tab replacement / window switcher.
      # Paid app; install is declarative, but the licence has to be
      # entered by hand once after first launch (Contexts → Preferences
      # → Licence). Licence key lives in the original purchase email
      # (also stashed in 1Password).
      "contexts"
    ];
    taps = [
      "manaflow-ai/cmux"
      "nikitabobko/tap"
    ];
  };
}
