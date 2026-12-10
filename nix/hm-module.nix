# home-manager module: `programs.irori.plugins` puts plugins in ~/.config/irori/plugins/<id>.
# Nix only decides which plugins are there; switching them on and off stays in irori's
# Settings > Plugins (settings.json), so a plugin installed here starts off.
{ config, lib, ... }:
let
  cfg = config.programs.irori;
  idOf = p: p.pluginId or (throw "programs.irori.plugins: ${p.name or "a plugin"} has no pluginId; build it with irori's lib.mkPlugin");
in
{
  options.programs.irori.plugins = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [ ];
    example = lib.literalExpression "[ irori.packages.\${pkgs.system}.plugin-pomodoro ]";
    description = ''
      irori plugins (built with irori's `lib.mkPlugin`), linked into ~/.config/irori/plugins/<id>.
      Turn them on in Settings > Plugins; press Rescan there (or restart the shell) after a switch.
    '';
  };

  config = lib.mkIf (cfg.plugins != [ ]) {
    assertions = [{
      assertion = lib.allUnique (map idOf cfg.plugins);
      message = "programs.irori.plugins: two plugins have the same id";
    }];
    xdg.configFile = lib.listToAttrs (map (p: lib.nameValuePair "irori/plugins/${idOf p}" { source = p; }) cfg.plugins);
  };
}
