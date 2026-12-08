{ pkgs, ... }:
{
  system.stateVersion = "26.05";
  networking.hostName = "qs-dev";

  programs.hyprland.enable = true;
  hardware.graphics.enable = true;
  programs.ydotool.enable = true;
  environment.systemPackages = with pkgs; [ quickshell wayvnc grim slurp wtype jq foot ];
  environment.etc."hypr/hyprland.conf".source = ./hyprland.conf;

  # uid 1000 = host seita, so the 9p-shared quickshell dir is writable from both sides.
  users.users.dev = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" "ydotool" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA7V97P5fsrTgvgYdianroJvmghVb4chuuCgvdin1zBK seita@seita-nixos-baremetal"
    ];
  };
  security.sudo.wheelNeedsPassword = false;
  services.openssh.enable = true;

  services.greetd = {
    enable = true;
    settings.default_session = { command = "Hyprland --config /etc/hypr/hyprland.conf"; user = "dev"; };
  };
  networking.firewall.allowedTCPPorts = [ 22 5900 ];

  virtualisation.vmVariant.virtualisation = {
    memorySize = 6144;
    cores = 4;
    diskSize = 8192;
    graphics = true;  # false adds -nographic, which overrides -display egl-headless
    sharedDirectories.qs = {
      source = "/home/seita/src/qs-dev/quickshell";
      target = "/home/dev/.config/quickshell";
    };
    forwardPorts = [
      { from = "host"; host.address = "127.0.0.1"; host.port = 2222; guest.port = 22; }
      # Bound on all host interfaces; the host firewall opens 5900 on tailscale0 only.
      { from = "host"; host.port = 5900; guest.port = 5900; }
    ];
    # Render on the GTX 1660 SUPER (04:00.0); the 3060 Ti is kept for the LLM services.
    qemu.options = [
      "-device virtio-vga-gl"
      "-display egl-headless,gl=on,rendernode=/dev/dri/by-path/pci-0000:04:00.0-render"
    ];
  };
}
