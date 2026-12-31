{
  description = "irori: a Quickshell shell for Hyprland, plus its dev VM (qs-dev.nix) and host-side qsdev command";

  # Same nixpkgs rev as the host flake so the VM closure reuses the host store.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/1f607aa79b6356ed45d3cd3c8079c196e79efa2c";
  # The dev VM runs the Hyprland the laptops run (0.57, Lua config only); irori needs 0.57+.
  # Its own nixpkgs (not ours) so hyprland.cachix.org has the build. Users of the flake can
  # point it at theirs: inputs.irori.inputs.hyprland.follows = "hyprland".
  inputs.hyprland.url = "github:hyprwm/Hyprland/v0.57.0";

  outputs = { nixpkgs, hyprland, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      qmlDir = pkgs.qt6.qtbase.qtQmlPrefix;
      # A plugin folder as a package (plugin.json at its root), for programs.irori.plugins.
      # Fails the build if plugin.json is not valid JSON or its id is not `id`.
      mkPlugin = { pkgs, id, src }: pkgs.runCommandLocal "irori-plugin-${id}" {
        nativeBuildInputs = [ pkgs.jq ];
        passthru.pluginId = id;
      } ''
        cp -r ${src} $out
        chmod -R u+w $out
        [ "$(jq -r .id $out/plugin.json)" = ${pkgs.lib.escapeShellArg id} ] \
          || { echo "plugin.json: id is not ${id}" >&2; exit 1; }
      '';
      # irori's version (vX.Y.Z tags; release-please bumps the manifest with quickshell/Version.qml).
      version = (builtins.fromJSON (builtins.readFile ./.release-please-manifest.json)).".";
      # `nix run .#qmllint` (run from the repo root): the shared-component / type-scale check (ci/components.py),
      # then qmllint over quickshell/ against the pinned Qt + Quickshell. Fails if either fails.
      qmlLint = pkgs.writeShellApplication {
        name = "irori-qmllint";
        runtimeInputs = [ pkgs.qt6.qtdeclarative pkgs.python3 pkgs.coreutils pkgs.findutils pkgs.gnugrep pkgs.gnused ];
        text = ''
          export QUICKSHELL_QML=${pkgs.quickshell}/${qmlDir}
          status=0
          python3 ci/components.py || status=$?
          bash ci/qmllint.sh -I ${pkgs.qt6.qtdeclarative}/${qmlDir} "$@" || status=$?
          exit "$status"
        '';
      };
      # Host-side dev VM control: `nix run .#qsdev -- up` (boot), or install it as a command.
      qsdev = import ./nix/qsdev.nix { inherit pkgs; };
    in {
      lib = { inherit mkPlugin version; };
      # home-manager: programs.irori.enable (the shell as a user service, restarted on switch when it changes)
      # and programs.irori.plugins = [ ... ] (Nix installs them; Settings > Plugins turns them on).
      homeManagerModules.default = import ./nix/hm-module.nix { shell = ./quickshell; };
      # NixOS: services.irori.enable installs what the shell needs from the system (tools, UPower, dconf,
      # hyprlock, cliphist) and a Secret Service (services.irori.keyring.provider, "auto" by default).
      nixosModules.default = ./nix/nixos-module.nix;

      packages.x86_64-linux = {
        plugin-pomodoro = mkPlugin { inherit pkgs; id = "pomodoro"; src = ./examples/plugins/pomodoro; };
        qmllint = qmlLint;
        qsdev = qsdev;
      };
      apps.x86_64-linux.qsdev = { type = "app"; program = "${qsdev}/bin/qsdev"; };

      # Pure-development shell (no VM): Qt's QML tooling (qmllint, qmlls, qmlformat, ...), python3 / jq
      # for ci/components.py and plugin.json checks, and `irori-qmllint` on PATH.
      devShells.x86_64-linux.default = pkgs.mkShell {
        name = "irori-dev";
        packages = [ pkgs.qt6.qtdeclarative pkgs.python3 pkgs.jq pkgs.git qmlLint ];
        QUICKSHELL_QML = "${pkgs.quickshell}/${qmlDir}";
        shellHook = ''
          echo "irori dev shell: qmllint, qmlls, qmlformat, irori-qmllint, python3, jq"
          echo "  lint:   nix run .#qmllint   (or irori-qmllint from the repo root)"
          echo "  verify: nix run .#qsdev -- up"
        '';
      };

      nixosConfigurations.qs-dev = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit hyprland; };
        modules = [ ./qs-dev.nix ];
      };
    };
}
