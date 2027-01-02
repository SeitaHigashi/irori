{ pkgs, hyprland, lib, ... }:
let
  # Set by `qsdev up` (impure build): the checkout to share over 9p, the host
  # DRM render node for virgl, and the host's SSH public keys. The defaults
  # keep plain `nix build .#nixosConfigurations.qs-dev` working on baremetal.
  env = name: default:
    let v = builtins.getEnv name;
    in if v == "" then default else v;
  repo = env "QSDEV_REPO" "/home/seita/src/irori";
  render = env "QSDEV_RENDER" "/dev/dri/by-path/pci-0000:04:00.0-render";
  wallpapers = env "QSDEV_WALLPAPERS" "${repo}/wallpapers";
  sshKeys = lib.filter (k: k != "") (lib.splitString "\n" (env "QSDEV_SSH_KEYS"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA7V97P5fsrTgvgYdianroJvmghVb4chuuCgvdin1zBK seita@seita-nixos-baremetal"));
  # Host-side forwarded ports (guest side stays 22 / 5900; wayvnc listens on 5900).
  sshPort = lib.toInt (env "QSDEV_SSH_PORT" "2222");
  vncPort = lib.toInt (env "QSDEV_VNC_PORT" "5900");
  # Plugin checkouts to mount at ~/.config/irori/plugins/<id>: "id=host/path" entries, colon separated
  # (set by qsdev or a plugin's dev flake). The source is a string, not copied to the store, so host
  # edits stay visible over 9p (run `qsdev reload` after changing QML).
  pluginSpecs = lib.filter (s: s != "") (lib.splitString ":" (env "QSDEV_PLUGINS" ""));
  plugin = spec:
    let m = builtins.match "([A-Za-z0-9._-]+)=(.+)" spec;
    in if m == null then throw "qs-dev: QSDEV_PLUGINS: expected id=path, got '${spec}'"
       else { id = builtins.elemAt m 0; path = builtins.elemAt m 1; };
  plugins = map plugin pluginSpecs;
  # Extra NixOS modules from a plugin's dev flake (colon-separated host paths).
  extraModules = map (m: import m)
    (lib.filter (s: s != "") (lib.splitString ":" (env "QSDEV_EXTRA_MODULES" "")));
in
{
  imports = extraModules;

  system.stateVersion = "26.05";
  networking.hostName = "qs-dev";
  time.timeZone = "Asia/Tokyo";

  # Hyprland 0.57 from its flake (nixpkgs is behind), with the mesa of the nixpkgs it was built
  # against, as on the laptops (dotfiles nixos/shared/hyprland-irori.nix).
  programs.hyprland = {
    enable = true;
    package = hyprland.packages.x86_64-linux.hyprland;
    portalPackage = hyprland.packages.x86_64-linux.xdg-desktop-portal-hyprland;
  };
  hardware.graphics.package = hyprland.inputs.nixpkgs.legacyPackages.x86_64-linux.mesa;
  # Quickshell 0.3.2 like the laptops (workspace addresses, which Hyprland 0.57 reports); ours has 0.3.0.
  hardware.graphics.enable = true;
  programs.ydotool.enable = true;
  programs.hyprlock.enable = true;   # power menu "lock" (also sets up its PAM service)
  environment.systemPackages = with pkgs; [ hyprland.inputs.nixpkgs.legacyPackages.x86_64-linux.quickshell wayvnc grim slurp wtype jq foot swww matugen
    hyprsunset brightnessctl   # Control Center: night light, brightness
    cliphist wl-clipboard wf-recorder libnotify   # clipboard history, capture, notify-send
    curl libsecret             # plugin tokens (secret-tool), e.g. irori-notion-calendar
    networkmanagerapplet       # nm-applet: a tray item to test the tray with
    gnome-network-displays     # Control Center Cast tile (opens it; no real receiver in the VM)
    (mpv.override { scripts = [ mpvScripts.mpris ]; })  # MPRIS test player
    cava                       # audio visualizer (services/Visualizer.qml)
    qt6.qtimageformats         # WebP artwork (Spotify playlist covers)
    glib adw-gtk3 gtk4.dev     # Color mode: gsettings, GTK3 light/dark theme, gtk4-demo to look at
  ];
  programs.dconf.enable = true;   # gsettings store for color-scheme / gtk-theme
  # gsettings needs the org.gnome.desktop.interface schema on XDG_DATA_DIRS ("No schemas installed" otherwise).
  environment.sessionVariables.XDG_DATA_DIRS = [ "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}" ];
  # Apps read the desktop color-scheme through the portal's Settings interface (gtk backend).
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  fonts.packages = with pkgs; [ inter nerd-fonts.jetbrains-mono ];
  # swww ships as awww (renamed upstream). Data sources for the bar: Pipewire (volume),
  # NetworkManager (Quickshell.Networking), UPower (battery; none in the VM).
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    # The VM has no sound card; a null sink gives the bar a default sink with a volume.
    extraConfig.pipewire."10-null-sink"."context.objects" = [{
      factory = "adapter";
      args = {
        "factory.name" = "support.null-audio-sink";
        "node.name" = "null-sink";
        "node.description" = "Null Output";
        "media.class" = "Audio/Sink";
        "audio.position" = "FL,FR";
      };
    } {
      # Null mic, so the Control Center microphone tile has a default source.
      factory = "adapter";
      args = {
        "factory.name" = "support.null-audio-sink";
        "node.name" = "null-source";
        "node.description" = "Null Input";
        "media.class" = "Audio/Source";   # not /Virtual: Quickshell gives those no `audio`
        "audio.position" = "FL,FR";
      };
    }];
  };
  networking.networkmanager.enable = true;
  # Fake Wi-Fi for the Control Center's Wi-Fi page: mac80211_hwsim makes wlan0 (NetworkManager's) and
  # wlan1, where hostapd serves "irori-open" (no password) and "irori-wpa2" (password "irori1234"),
  # and dnsmasq hands out addresses on both (10.99.0.0/24, 10.99.1.0/24; no DNS).
  boot.kernelModules = [ "mac80211_hwsim" ];
  boot.extraModprobeConfig = "options mac80211_hwsim radios=2";
  networking.networkmanager.unmanaged = [ "wlan1" "wlan1_1" ];   # hostapd's two BSSes
  # qemu-vm.nix forces networking.wireless.enable off (mkVMOverride, priority 10), which leaves
  # NetworkManager without wpa_supplicant; win back by one priority step for the fake radio.
  virtualisation.vmVariant.networking.wireless.enable = pkgs.lib.mkOverride 9 true;
  systemd.services.irori-fake-ap = {
    description = "hostapd on the mac80211_hwsim radio wlan1 (fake access points)";
    wantedBy = [ "multi-user.target" ];
    after = [ "sys-subsystem-net-devices-wlan1.device" ];
    bindsTo = [ "sys-subsystem-net-devices-wlan1.device" ];
    serviceConfig.ExecStart = "${pkgs.hostapd}/bin/hostapd ${pkgs.writeText "irori-fake-ap.conf" ''
      interface=wlan1
      driver=nl80211
      hw_mode=g
      channel=6
      ssid=irori-open
      bss=wlan1_1
      ssid=irori-wpa2
      wpa=2
      wpa_key_mgmt=WPA-PSK
      rsn_pairwise=CCMP
      wpa_passphrase=irori1234
    ''}";
  };
  systemd.services.irori-fake-dhcp = {
    description = "DHCP for the fake access points";
    wantedBy = [ "irori-fake-ap.service" ];
    after = [ "irori-fake-ap.service" ];
    bindsTo = [ "irori-fake-ap.service" ];
    path = [ pkgs.iproute2 ];
    script = ''
      # hostapd adds wlan1_1 (the second BSS) once it is up.
      for _ in $(seq 50); do [ -e /sys/class/net/wlan1_1 ] && break; sleep 0.2; done
      ip addr replace 10.99.0.1/24 dev wlan1
      ip addr replace 10.99.1.1/24 dev wlan1_1
      exec ${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --port=0 --bind-interfaces \
        --interface=wlan1 --interface=wlan1_1 --except-interface=lo \
        --dhcp-range=10.99.0.10,10.99.0.99,1h --dhcp-range=10.99.1.10,10.99.1.99,1h
    '';
  };
  # DHCP over the fake air: wlan0 and wlan1 sit in one kernel, so don't filter them (dev VM only).
  networking.firewall.trustedInterfaces = [ "wlan0" "wlan1" "wlan1_1" ];
  networking.firewall.checkReversePath = false;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;   # Control Center power profiles
  hardware.bluetooth.enable = true;   # no adapter in the VM; the tile shows "No adapter"
  # ThemeSync writes qt5ct/qt6ct color schemes; Qt apps read them through the qtct platform theme.
  qt = { enable = true; platformTheme = "qt5ct"; };
  security.polkit.enable = true;   # Quickshell is the agent (popups/Polkit.qml)
  # IME indicator in the right island reads fcitx5-remote. Mozc is in the group (Ctrl+Space / fcitx5-remote -o
  # turns it on) so the launcher's kana search can be tested; ignoreUserConfig keeps an old ~/.config/fcitx5/profile
  # (keyboard-us only) from hiding it.
  i18n.inputMethod = {
    enable = true; type = "fcitx5";
    fcitx5.addons = [ pkgs.fcitx5-mozc ];
    fcitx5.ignoreUserConfig = true;
    fcitx5.settings.inputMethod = {
      "Groups/0" = { Name = "Default"; "Default Layout" = "us"; DefaultIM = "keyboard-us"; };
      "Groups/0/Items/0" = { Name = "keyboard-us"; Layout = ""; };
      "Groups/0/Items/1" = { Name = "mozc"; Layout = ""; };
      GroupOrder."0" = "Default";
    };
  };
  environment.etc."hypr/hyprland.lua".source = ./hyprland.lua;

  # uid 1000 = host seita, so the 9p-shared quickshell dir is writable from both sides.
  users.users.dev = {
    isNormalUser = true;
    # Throwaway VM password so hyprlock (power menu "lock") can be unlocked; ssh stays key-only.
    initialPassword = "dev";
    uid = 1000;
    extraGroups = [ "wheel" "ydotool" "networkmanager" ];
    openssh.authorizedKeys.keys = sshKeys;
  };
  security.sudo.wheelNeedsPassword = false;
  # ~/Pictures and ~/.config are created root-owned by the 9p mounts; capture output and ThemeSync
  # (matugen writing ~/.config/gtk-4.0 etc.) need them to be the user's.
  systemd.tmpfiles.rules = [
    "d /home/dev/.config 0755 dev users -"
    "d /home/dev/.config/irori 0755 dev users -"
    "d /home/dev/.config/irori/plugins 0755 dev users -"
    "d /home/dev/Pictures/Screenshots 0755 dev users -"
    "d /home/dev/Videos/Recordings 0755 dev users -"
  ];
  services.openssh = { enable = true; settings.PasswordAuthentication = false; };

  services.greetd = {
    enable = true;
    settings.default_session = { command = "Hyprland --config /etc/hypr/hyprland.lua"; user = "dev"; };
  };
  networking.firewall.allowedTCPPorts = [ 22 5900 ];

  virtualisation.vmVariant.virtualisation = {
    memorySize = 6144;
    cores = 4;
    diskSize = 8192;
    graphics = true;  # false adds -nographic, which overrides -display egl-headless
    # Plugin checkouts from QSDEV_PLUGINS, mounted at the folder name irori loads (<id> == plugin.json id).
    sharedDirectories = lib.listToAttrs (map (p: lib.nameValuePair "plugin-${p.id}" {
      source = p.path;
      target = "/home/dev/.config/irori/plugins/${p.id}";
    }) plugins) // {
      qs = {
        source = "${repo}/quickshell";
        target = "/home/dev/.config/quickshell";
      };
      # Sample wallpapers for the picker (generated on the host, not committed).
      wallpapers = {
        source = wallpapers;
        target = "/home/dev/Pictures/wallpapers";
      };
    };
    forwardPorts = [
      { from = "host"; host.address = "127.0.0.1"; host.port = sshPort; guest.port = 22; }
      # Bound on all host interfaces; the host firewall opens the VNC port on tailscale0 only.
      { from = "host"; host.port = vncPort; guest.port = 5900; }
    ];
    # Render on the host GPU: GTX 1660 SUPER (04:00.0) by default on baremetal;
    # qsdev up picks another render node on laptops.
    qemu.options = [
      "-device virtio-vga-gl"
      "-display egl-headless,gl=on,rendernode=${render}"
    ];
  };
}
