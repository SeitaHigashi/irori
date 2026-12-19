# Evaluates nix/nixos-module.nix against a nixpkgs (default: the flake's pin) in the keyring cases and checks the
# result: `nix eval --impure --json --expr 'import ./ci/nixos-module.nix { nixpkgs = builtins.getFlake "github:NixOS/nixpkgs/nixos-unstable"; }'`.
# Weekly CI runs it on nixos-unstable, so a nixpkgs rename that breaks the module shows up before users hit it.
{ nixpkgs ? (builtins.getFlake (toString ../.)).inputs.nixpkgs }:
let
  mk = extra: (nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [ ../nix/nixos-module.nix extra {
      boot.loader.grub.enable = false;
      fileSystems."/" = { device = "none"; fsType = "tmpfs"; };
      system.stateVersion = "25.11";
      services.irori.enable = true;
    } ];
  }).config;
  check = name: c: want:
    let got = {
      gnomeKeyring = c.services.gnome.gnome-keyring.enable;
      greetdUnlock = c.security.pam.services.greetd.enableGnomeKeyring or false;
      warnings = builtins.length c.warnings;
    }; in
    # toplevel forces every package name and option the module uses
    builtins.seq c.system.build.toplevel.drvPath
      (if got == want then true else throw "${name}: got ${builtins.toJSON got}, want ${builtins.toJSON want}");
in [
  (check "auto + greetd" (mk { services.greetd.enable = true; }) { gnomeKeyring = true; greetdUnlock = true; warnings = 0; })
  (check "auto + Plasma 6" (mk { services.desktopManager.plasma6.enable = true; }) { gnomeKeyring = false; greetdUnlock = false; warnings = 0; })
  (check "auto + pass-secret-service" (mk { services.passSecretService.enable = true; }) { gnomeKeyring = false; greetdUnlock = false; warnings = 0; })
  (check "none" (mk { services.irori.keyring.provider = "none"; }) { gnomeKeyring = false; greetdUnlock = false; warnings = 0; })
  (check "kwallet" (mk { services.irori.keyring.provider = "kwallet"; }) { gnomeKeyring = false; greetdUnlock = false; warnings = 0; })
  (check "keepassxc + gnome-keyring" (mk { services.irori.keyring.provider = "keepassxc"; services.gnome.gnome-keyring.enable = true; }) { gnomeKeyring = true; greetdUnlock = false; warnings = 1; })
]
