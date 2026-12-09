{
  description = "irori: a Quickshell shell for Hyprland, plus its dev VM (guest side, nixosConfigurations.qs-dev). Host side lives in ~/.dotfiles/seita-nixos-baremetal/modules/qs-dev.nix";

  # Same nixpkgs rev as the host flake so the VM closure reuses the host store.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/1f607aa79b6356ed45d3cd3c8079c196e79efa2c";

  outputs = { nixpkgs, ... }: {
    nixosConfigurations.qs-dev = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [ ./qs-dev.nix ];
    };
  };
}
