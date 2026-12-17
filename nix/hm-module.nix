# home-manager module.
# - programs.irori.enable: links the shell's QML at ~/.config/quickshell and runs it as the systemd user
#   service irori.service, restarted by `home-manager switch` / `nixos-rebuild switch` only when the QML,
#   the plugins or the Quickshell package changed.
# - programs.irori.plugins: puts plugins in ~/.config/irori/plugins/<id>. Nix only decides which plugins are
#   there; switching them on and off stays in irori's Settings > Plugins (settings.json), so a plugin
#   installed here starts off.
# `shell` is this flake's quickshell/ (flake.nix passes it in).
{ shell }:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.irori;
  # Its own store path, named by the QML alone: other commits to the repo don't change it.
  qml = builtins.path { path = shell; name = "irori-quickshell"; };
  idOf = p: p.pluginId or (throw "programs.irori.plugins: ${p.name or "a plugin"} has no pluginId; build it with irori's lib.mkPlugin");
in
{
  options.programs.irori = {
    enable = lib.mkEnableOption ''
      irori: link its QML at ~/.config/quickshell and start it as the systemd user service irori.service.
      The service starts with `programs.irori.systemd.target` and is restarted by a switch when irori,
      its plugins or Quickshell changed'';

    package = lib.mkPackageOption pkgs "quickshell" { };

    systemd.target = lib.mkOption {
      type = lib.types.str;
      default = "hyprland-session.target";
      description = ''
        The systemd user target that starts and stops irori. The default comes from home-manager's
        Hyprland module (`wayland.windowManager.hyprland.systemd.enable`, on by default); with UWSM use
        "graphical-session.target". The service only sees the systemd user environment, so import the
        session's variables (e.g. `wayland.windowManager.hyprland.systemd.variables = [ "--all" ]`) if
        irori needs more than the defaults (input method, Qt platform theme, ...).
      '';
    };

    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "[ irori.packages.\${pkgs.system}.plugin-pomodoro ]";
      description = ''
        irori plugins (built with irori's `lib.mkPlugin`), linked into ~/.config/irori/plugins/<id>.
        Turn them on in Settings > Plugins. With `enable`, a switch that changes them restarts irori;
        otherwise press Rescan there (or restart the shell) after a switch.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.plugins != [ ]) {
      assertions = [{
        assertion = lib.allUnique (map idOf cfg.plugins);
        message = "programs.irori.plugins: two plugins have the same id";
      }];
      xdg.configFile = lib.listToAttrs (map (p: lib.nameValuePair "irori/plugins/${idOf p}" { source = p; }) cfg.plugins);
    })

    (lib.mkIf cfg.enable {
      home.packages = [ cfg.package ]; # `qs ipc call ...` from keybinds
      xdg.configFile."quickshell".source = qml;

      systemd.user.services.irori = {
        Unit = {
          Description = "irori, a Quickshell shell for Hyprland";
          Documentation = "https://github.com/SeitaHigashi/irori";
          After = [ cfg.systemd.target ];
          # Stops with the session, so it doesn't crash-loop after Hyprland exits.
          PartOf = [ cfg.systemd.target ];
          # Part of the unit file: when one changes, home-manager's sd-switch restarts the service.
          X-Restart-Triggers = map toString ([ qml cfg.package ] ++ cfg.plugins);
        };
        Service = {
          ExecStart = lib.getExe cfg.package;
          Restart = "on-failure";
        };
        Install.WantedBy = [ cfg.systemd.target ];
      };
    })
  ];
}
