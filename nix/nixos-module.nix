# NixOS module: what irori needs from the system, so a host only has to say `services.irori.enable = true`.
# The shell itself (QML, user service, plugins) is the home-manager module (nix/hm-module.nix).
#
# - Runtime tools the shell calls (capture, clipboard, wallpaper, colours, secret-tool, ...): missing ones fail
#   silently (no screenshot, empty clipboard history), so they are all installed here.
# - Services it talks to over D-Bus: UPower (battery), dconf + the GTK portal (Color mode), a Secret Service
#   (tokens of the Notion calendar and Nature Remo plugins, irori-agent, ...), hyprlock's PAM service (lock).
# - services.irori.keyring.provider picks the Secret Service. "auto" keeps one the system already has and
#   only adds gnome-keyring (unlocked at login by PAM) when there is none, so two never run at once.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.irori;
  kcfg = cfg.keyring;

  # Secret Services this module can see the system already provides. gnome-keyring itself is not read here:
  # "auto" may be the one turning it on (reading it would recurse), and turning it on twice is harmless.
  # Read through `on`: an option nixpkgs renames or drops counts as off instead of failing the evaluation.
  on = path: lib.attrByPath path false config == true;
  others = lib.optional (on [ "services" "desktopManager" "plasma6" "enable" ]) "KWallet (Plasma)"
    ++ lib.optional (on [ "services" "passSecretService" "enable" ]) "pass-secret-service";

  provider =
    if kcfg.provider == "auto" then (if others == [ ] then "gnome-keyring" else "existing")
    else kcfg.provider;

  pamFor = attrs: lib.genAttrs kcfg.pamServices (_: attrs);
in
{
  options.services.irori = {
    enable = lib.mkEnableOption ''
      the system side of irori: its runtime tools, UPower, dconf and the GTK portal, hyprlock, the clipboard
      history service and a Secret Service (see `services.irori.keyring`). Pair it with the home-manager
      module's `programs.irori.enable`'';

    clipboardHistory = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Run `wl-paste --watch cliphist store` as a user service on graphical-session.target, which feeds
        irori's clipboard history panel. Turn it off if your compositor config already starts it.
      '';
    };

    keyring = {
      provider = lib.mkOption {
        type = lib.types.enum [ "auto" "gnome-keyring" "kwallet" "keepassxc" "none" ];
        default = "auto";
        description = ''
          The Secret Service (org.freedesktop.secrets) that keeps irori's tokens (`secret-tool`).
          - "auto": keep one the system already provides (gnome-keyring, KWallet with Plasma,
            pass-secret-service) and add nothing; otherwise turn on gnome-keyring, unlocked at login by
            the PAM services in `pamServices`.
          - "gnome-keyring": gnome-keyring, unlocked by `pamServices`.
          - "kwallet": kwalletd (D-Bus activated) and pam_kwallet on `pamServices`. Its Secret Service
            needs KWallet 6 (Plasma 6 / kdePackages).
          - "keepassxc": installs KeePassXC. Turn on Settings > Secret Service Integration in it, and keep
            KeePassXC running (e.g. autostart), since it owns the D-Bus name only while open.
          - "none": add nothing; you provide a Secret Service yourself.
        '';
      };

      pamServices = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "login" ]
          ++ lib.optional (on [ "services" "greetd" "enable" ]) "greetd"
          ++ lib.optional (on [ "services" "displayManager" "sddm" "enable" ]) "sddm"
          ++ lib.optional (on [ "services" "displayManager" "ly" "enable" ]) "ly";
        defaultText = lib.literalExpression ''[ "login" ] plus "greetd" / "sddm" / "ly" when that greeter is enabled'';
        description = ''
          PAM services that unlock the keyring with the login password (gnome-keyring and kwallet only).
          Without the greeter's service here the keyring asks for its password on first use.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      environment.systemPackages = with pkgs; [
        grim slurp wf-recorder     # capture
        cliphist wl-clipboard      # clipboard history
        hyprsunset brightnessctl   # night light, brightness
        awww matugen               # wallpaper + colours (swww was renamed awww)
        libsecret libnotify curl jq  # secret-tool, notify-send, plugins
        cava                       # audio visualizer
        playerctl                  # media keys, irori-agent's now_playing
        qt6.qtimageformats         # WebP artwork
        socat                      # MCP server bridge (AI tools)
        adw-gtk3 glib              # Color mode: GTK3 light/dark theme, gsettings
      ];
      fonts.packages = with pkgs; [ inter nerd-fonts.jetbrains-mono ];

      programs.hyprlock.enable = lib.mkDefault true;        # lock (power menu), with its PAM service
      services.upower.enable = lib.mkDefault true;          # battery (right island, Low battery mode)
      programs.dconf.enable = lib.mkDefault true;           # Color mode's gsettings
      xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ]; # serves color-scheme to browsers / libadwaita
      # gsettings needs the org.gnome.desktop.interface schema, else "No schemas installed".
      environment.sessionVariables.XDG_DATA_DIRS = [
        "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}"
      ];
      # ThemeSync writes qt5ct / qt6ct colour schemes; Qt apps read them through qtct.
      qt.enable = lib.mkDefault true;
      qt.platformTheme = lib.mkDefault "qt5ct";

      systemd.user.services.cliphist = lib.mkIf cfg.clipboardHistory {
        description = "Clipboard history (wl-paste -> cliphist)";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --watch ${pkgs.cliphist}/bin/cliphist store";
          Restart = "on-failure";
        };
      };

      warnings =
        let
          running = lib.optional (on [ "services" "gnome" "gnome-keyring" "enable" ]) "gnome-keyring"
            ++ others ++ lib.optional (kcfg.provider == "keepassxc") "KeePassXC";
        in
        lib.optional (lib.length running > 1)
          "services.irori.keyring: more than one Secret Service is enabled (${lib.concatStringsSep ", " running}); only the first to start owns org.freedesktop.secrets. Keep one."
        ;
    }

    (lib.mkIf (provider == "gnome-keyring") {
      services.gnome.gnome-keyring.enable = true;
      security.pam.services = pamFor { enableGnomeKeyring = true; };
    })

    (lib.mkIf (provider == "kwallet") {
      environment.systemPackages = [ pkgs.kdePackages.kwallet pkgs.kdePackages.kwalletmanager ];
      services.dbus.packages = [ pkgs.kdePackages.kwallet ];
      security.pam.services = pamFor { kwallet = { enable = true; package = pkgs.kdePackages.kwallet-pam; }; };
    })

    (lib.mkIf (provider == "keepassxc") {
      environment.systemPackages = [ pkgs.keepassxc ];
    })
  ]);
}
