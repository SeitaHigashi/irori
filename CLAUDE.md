# qs-dev

Guest side of a Hyprland + Quickshell dev VM. Host side (the `qsdev` wrapper, 5900 on tailscale0)
is `~/.dotfiles/seita-nixos-baremetal/modules/qs-dev.nix`; this flake is referenced by path only.

- `qs-dev.nix` — guest NixOS config (`nixosConfigurations.qs-dev`); nixpkgs pinned to the host's rev.
- `hyprland.conf` — guest Hyprland config (mod = ALT), starts `qs` and `wayvnc 0.0.0.0 5900`.
- `quickshell/` — the Quickshell config, 9p-mounted at the guest's `~/.config/quickshell`.

Disk image and VM log: `~/.local/state/qs-dev/` (delete `qs-dev.qcow2` to reset the guest).
Rendering: virgl on the GTX 1660 SUPER (`renderD128`, 04:00.0); the 3060 Ti is left to the LLMs.

## Work loop

1. Edit QML in `quickshell/` on the host.
2. `qsdev reload` — required: 9p does not forward host inotify, so Quickshell's own live reload never fires.
3. `qsdev log [n]` for errors, `qsdev shot [path]` then Read the PNG (default `~/share/out/qs-dev/`).
4. `qsdev click x y` / `type text` / `key name` / `ipc ...` / `hypr ...` to exercise it.

`qsdev up` boots (rebuilds if the guest changed — reboot the VM to apply), `qsdev down` powers off,
`qsdev ssh <cmd>` runs a guest command. People connect with a VNC viewer to `<host tailnet name>:5900`.
