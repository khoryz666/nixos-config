# INTENT: a disposable browser VM. Boots straight into Chrome, all traffic goes
# through the VPN or nowhere, and nothing survives closing the window except the
# list of visited addresses and text copied out.
# Build, or update Chrome:
#   nix build --impure -f ~/nixos-config/quickemu/browser.nix -o ~/VMs/browser/image
# On a new machine also, once:
#   ln -s image/browser.qcow2 ~/VMs/browser/disk.qcow2
#   touch ~/VMs/browser/links     # Ctrl+Alt+J opens these addresses, one per line
#   the key: see browser-vpn.conf
let
  nixpkgs = (builtins.getFlake "git+file://${toString ../.}").inputs.nixpkgs;
  system = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [ ({ pkgs, lib, ... }: let
      # Opens the addresses in the host's ~/VMs/browser/links, one per line.
      keys = pkgs.writeText "sxhkdrc" ''
        ctrl + alt + j
          xargs -r -d '\n' ${pkgs.google-chrome}/bin/google-chrome-stable -- < /run/links
      '';
      # Appends each visited address to the host's ~/Videos/browser-vm.log.
      # shortcut: Chrome saves its history about every 10 s, so the last pages before closing can be missing.
      visits = pkgs.writeShellScript "visits" ''
        last=0
        snap=$(mktemp -d)
        trap 'rm -rf "$snap"' EXIT
        src="$HOME/.config/google-chrome/Default/History"
        while sleep 3; do
          [ -f "$src" ] || continue
          cp -f "$src" "$snap/History" 2>/dev/null || continue
          cp -f "$src-wal" "$snap/History-wal" 2>/dev/null || rm -f "$snap/History-wal"
          cp -f "$src-shm" "$snap/History-shm" 2>/dev/null || rm -f "$snap/History-shm"
          while IFS='|' read -r id line; do
            echo "$line" > /dev/virtio-ports/visits && last=$id
          done < <(${pkgs.sqlite}/bin/sqlite3 "$snap/History" \
            "select v.id, datetime(v.visit_time/1000000-11644473600,'unixepoch','localtime')||'  '||u.url
             from visits v join urls u on u.id=v.url where v.id>$last order by v.id" 2>/dev/null)
        done
      '';
      fit = "${pkgs.xrandr}/bin/xrandr --output Virtual-1 --preferred"; # --auto leaves an output that is on as it is
    in {
      nixpkgs.config.allowUnfree = true;
      system.stateVersion = lib.trivial.release;
      documentation.enable = false;
      virtualisation.diskSize = 12 * 1024;
      image.modules.qemu.image.baseName = lib.mkForce "browser"; # browser/disk.qcow2 links to this name

      # Every boot is a first boot, so skip what a first boot would do.
      boot.growPartition = false;
      fileSystems."/".autoResize = lib.mkForce false;
      boot.loader.timeout = 0;
      boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" "virtio_scsi" "virtio_net" "virtio_gpu" ];
      boot.kernelParams = [ "quiet" ];
      boot.initrd.kernelModules = [ "qemu_fw_cfg" ]; # files handed in by browser.conf
      systemd.tmpfiles.rules = [ "C /run/links 0400 me users - /sys/firmware/qemu_fw_cfg/by_name/opt/links/raw" ];

      time.timeZone = "Asia/Kuala_Lumpur";
      services.udev.extraRules = ''SUBSYSTEM=="virtio-ports", ATTR{name}=="visits", OWNER="me"'';

      # The VPN. quickemu hands in browser-vpn.conf and its key.
      networking.hostName = "browser";
      networking.useNetworkd = true;
      networking.wg-quick.interfaces.vpn.configFile = "/sys/firmware/qemu_fw_cfg/by_name/opt/vpn/raw";
      networking.nftables.enable = true;
      networking.firewall.checkReversePath = "loose";
      # Kill switch. wg-quick marks WireGuard's own packets 51820; only those may use the real network.
      networking.nftables.tables.killswitch = {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority 0; policy drop;
            oifname { "lo", "vpn" } accept
            meta mark 51820 accept
            udp dport 67 accept
          }
        '';
      };

      services.spice-vdagentd.enable = true; # shares the clipboard with the host

      users.users.me = { isNormalUser = true; };
      services.displayManager.autoLogin = { enable = true; user = "me"; };
      services.xserver = {
        enable = true;
        excludePackages = [ pkgs.xterm ];
        displayManager.lightdm.enable = true;
        windowManager.openbox.enable = true;
        # Follow the size of the QEMU window. Then Chrome; closing it turns the VM off.
        displayManager.sessionCommands = ''
          ${pkgs.xset}/bin/xset s off -dpms
          ${fit}
          (${pkgs.xev}/bin/xev -root -event randr | while read -r _; do ${fit}; done) &
          ${pkgs.spice-vdagent}/bin/spice-vdagent
          ${visits} &
          ${pkgs.sxhkd}/bin/sxhkd -c ${keys} &
          (${pkgs.google-chrome}/bin/google-chrome-stable --start-maximized --no-first-run --password-store=basic; systemctl poweroff) &
        '';
      };
      services.pipewire = { enable = true; alsa.enable = true; pulse.enable = true; };
      hardware.graphics.enable = true;

      # Same choices as modules/software.nix on the host.
      programs.chromium = {
        enable = true;
        extensions = [ "ddkjiahejlhfcafbddmgiahcphecmpfh" ]; # uBlock Origin Lite
        defaultSearchProviderEnabled = true;
        defaultSearchProviderSearchURL = "https://duckduckgo.com/?q={searchTerms}";
        extraOpts = {
          DefaultSearchProviderName = "DuckDuckGo";
          BookmarkBarEnabled = false;
          BrowserSignin = 0;
          PasswordManagerEnabled = false;
          MetricsReportingEnabled = false;
          PromotionsEnabled = false;
          DefaultBrowserSettingEnabled = false;
          WebRtcIPHandling = "disable_non_proxied_udp";
        };
      };

      # Ctrl+Space, or a tap of left Shift: Chinese or English. libpinyin rather
      # than the host's Rime, which would rebuild its dictionary at each boot.
      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
        fcitx5.addons = with pkgs; [ qt6Packages.fcitx5-chinese-addons fcitx5-gtk ];
        fcitx5.settings.inputMethod = {
          GroupOrder."0" = "Default";
          "Groups/0" = { Name = "Default"; "Default Layout" = "us"; DefaultIM = "pinyin"; };
          "Groups/0/Items/0".Name = "keyboard-us";
          "Groups/0/Items/1".Name = "pinyin";
        };
        fcitx5.settings.globalOptions = {
          "Hotkey/TriggerKeys"."0" = "Control+space";
          "Hotkey/AltTriggerKeys"."0" = "Shift_L";
        };
      };
      fonts.packages = [ pkgs.noto-fonts-cjk-sans ];
    }) ];
  };
in
system.config.system.build.images.qemu
