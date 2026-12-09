{
  description = "irori: a Quickshell shell for Hyprland, plus its dev VM (guest side, nixosConfigurations.qs-dev). Host side lives in ~/.dotfiles/seita-nixos-baremetal/modules/qs-dev.nix";

  # Same nixpkgs rev as the host flake so the VM closure reuses the host store.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/1f607aa79b6356ed45d3cd3c8079c196e79efa2c";

  outputs = { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      qmlDir = pkgs.qt6.qtbase.qtQmlPrefix;
    in {
      nixosConfigurations.qs-dev = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ ./qs-dev.nix ];
      };

      # `nix run .#qmllint` (run from the repo root): qmllint over quickshell/ against the pinned Qt + Quickshell.
      packages.x86_64-linux.qmllint = pkgs.writeShellApplication {
        name = "irori-qmllint";
        runtimeInputs = [ pkgs.qt6.qtdeclarative pkgs.coreutils pkgs.findutils pkgs.gnugrep pkgs.gnused ];
        text = ''
          export QUICKSHELL_QML=${pkgs.quickshell}/${qmlDir}
          exec bash ci/qmllint.sh -I ${pkgs.qt6.qtdeclarative}/${qmlDir} "$@"
        '';
      };
    };
}
