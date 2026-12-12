{inputs, ...}:
{
  flake.nixosModules.gnome = {pkgs, lib, ...}:
  let
    vicinaeGnome = pkgs.gnomeExtensions.vicinae.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        # Keep the launcher above fullscreen windows. MosaicWM also ignores
        # "above" windows, but this only runs once the launcher has been shown,
        # after MosaicWM may already have evaluated it.
        substituteInPlace core/launcher/window-tracker.js \
          --replace-fail 'if (isTargetWindow(window, this.appClass)) {' \
            'if (isTargetWindow(window, this.appClass)) { window.make_above();'
      '';
    });
    mosaicwm = pkgs.stdenvNoCC.mkDerivation {
      pname = "gnome-shell-extension-mosaicwm";
      version = "unstable-${inputs.mosaicwm.shortRev}";
      src = inputs.mosaicwm;
      nativeBuildInputs = [ pkgs.glib ];
      dontBuild = true;
      postPatch = ''
        substituteInPlace extension/logger.js \
          --replace-fail 'const DEBUG = true;' 'const DEBUG = false;'

        # The Vicinae launcher is an ordinary window. Without this, MosaicWM
        # treats it as a tile and, when a fullscreen window is already open,
        # moves it (and the focus) to the next workspace through its sacred
        # window isolation path. Match case-insensitively because the Wayland
        # app_id and X11 WM_CLASS are not guaranteed to agree on casing.
        substituteInPlace extension/windowing.js \
          --replace-fail "    'Gnome-screenshot'," \
            "    'Gnome-screenshot', 'vicinae'," \
          --replace-fail 'if (wmClass && BLACKLISTED_WM_CLASSES.includes(wmClass)) {' \
            'if (wmClass && BLACKLISTED_WM_CLASSES.some(c => c.toLowerCase() === wmClass.toLowerCase())) {'
      '';
      installPhase = ''
        runHook preInstall
        extensionDir="$out/share/gnome-shell/extensions/${mosaicwm.extensionUuid}"
        mkdir -p "$extensionDir"
        cp -r extension/. "$extensionDir/"
        glib-compile-schemas "$extensionDir/schemas"
        runHook postInstall
      '';
      passthru.extensionUuid = "mosaicwm@cleomenezesjr.github.io";
      meta = {
        description = "Automatic mosaic window tiling for GNOME Shell";
        homepage = "https://github.com/CleoMenezesJr/MosaicWM";
        license = lib.licenses.gpl2Plus;
        platforms = lib.platforms.linux;
      };
    };
  in
  {
    assertions = [ {
      assertion = lib.elem (lib.versions.major pkgs.gnome-shell.version)
        (builtins.fromJSON (builtins.readFile "${inputs.mosaicwm}/extension/metadata.json")).shell-version;
      message = "The pinned MosaicWM extension must support the configured GNOME Shell version.";
    } ];
    # This forces GTK3/GTK4 apps (including flatpaks) to respect the cursor
    programs.dconf.enable = true;
    programs.dconf.profiles.user.databases = [{
      settings = {
        # "org/gnome/desktop/interface" = {
        #   cursor-theme = "phinger-cursors-light";
        #   cursor-size = pkgs.lib.gvariant.mkInt32 32; 
        # };

        # "org/gnome/desktop/background" = {
        #   "picture-uri" = cfg.wallpaper;
        #   "picture-uri-dark" = cfg.wallpaper;
        # };
        # "org/gnome/desktop/screensaver" = {
        #   "picture-uri" = cfg.wallpaper;
        # };
        "org/gnome/desktop/input-sources" = {
          sources = [
            (pkgs.lib.gvariant.mkTuple [
              "xkb"
              "us+altgr-intl"
            ])
          ];
        };

        "org/gnome/desktop/wm/keybindings" = {
          switch-input-source = pkgs.lib.gvariant.mkEmptyArray pkgs.lib.gvariant.type.string;
          close = ["<Super>q"];
          toggle-fullscreen = ["F11"];
          # move-to-workspace-left = ["<Shift><Super>comma"];
          # move-to-workspace-right = ["<Shift><Super>period"];
          switch-to-workspace-left = ["<Super>comma"];
          switch-to-workspace-right = ["<Super>period"];
        };

        "org/gnome/shell/keybindings" = {
          show-screenshot-ui = ["<Shift><Super>s"];
        };

        "org/gnome/settings-daemon/plugins/media-keys" = {
          custom-keybindings = [
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae/"
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/ghostty/"
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/firefox/"
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/nautilus/"
          ];
        };

        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae" = {
          name = "Vicinae";
          command = "${pkgs.vicinae}/bin/vicinae toggle";
          binding = "<Super>space";
        };

        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/ghostty" = {
          name = "Open Ghostty";
          command = "${pkgs.ghostty}/bin/ghostty --working-directory=~/";
          binding = "<Super>Return";
        };

        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/firefox" = {
          name = "Open Firefox";
          command = "${pkgs.firefox}/bin/firefox";
          binding = "<Super>b";
        };

        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/nautilus" = {
          name = "Open file explorer";
          command = "${pkgs.nautilus}/bin/nautilus --new-window";
          binding = "<Super>e";
        };

        "org/gnome/mutter" = {
          edge-tiling = true;
          dynamic-workspaces = true;
          # MosaicWM requires workspaces on every display.
          workspaces-only-on-primary = false;
        };

        "org/gnome/desktop/interface" = {
          enable-hot-corners = false;
          show-battery-percentage = true;
          clock-show-weekday = true;
        };


        "org/gnome/shell" = {
          disable-user-extensions = false;
          enabled-extensions = [
            mosaicwm.extensionUuid
            pkgs.gnomeExtensions.sticky-notes.extensionUuid
            pkgs.gnomeExtensions.coverflow-alt-tab.extensionUuid
            pkgs.gnomeExtensions.appindicator.extensionUuid
            pkgs.gnomeExtensions.kimpanel.extensionUuid
            vicinaeGnome.extensionUuid
          ];
          favorite-apps = [
              "firefox.desktop"
              "com.mitchellh.ghostty.desktop"
              "org.gnome.Nautilus.desktop"
              "anki.desktop"
              "com.spotify.Client.desktop"
              "fooyin.desktop"
              "signal.desktop"
          ];
        };
      };
    }];
    services.desktopManager.gnome.enable = true;
    environment.gnome.excludePackages = with pkgs; [
      gnome-tour
      epiphany
      gnome-characters
      gnome-font-viewer
      gnome-software
      simple-scan
      yelp # help viewer
      gnome-weather
      gnome-maps
      gnome-contacts
    ];
    environment.systemPackages = [
      pkgs.gnome-extensions-app
      pkgs.gnomeExtensions.gsconnect
      pkgs.gnomeExtensions.sticky-notes
      pkgs.gnomeExtensions.coverflow-alt-tab
      pkgs.gnomeExtensions.appindicator
      pkgs.gnomeExtensions.kimpanel
      vicinaeGnome
      mosaicwm
    ];
    programs.kdeconnect = {
      enable = true;
      package = lib.mkDefault pkgs.gnomeExtensions.gsconnect;
    };
  };
}
