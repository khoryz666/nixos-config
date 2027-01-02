# Disk layout. disko partitions, encrypts, formats and mounts this at install
# time, and it also supplies fileSystems."/" and "/boot".
# bin/install.sh asks for the disk and the LUKS passphrase and fills both in, in a
# temporary copy. The initrd asks for the passphrase at every boot.
# btrfs subvolumes keep /home and /nix out of root snapshots. The nested
# .snapshots subvolumes are where snapper keeps its snapshots (laptop.nix).
{
  disko.devices.disk.main = {
    device = "/dev/nvme0n1";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            settings.allowDiscards = true; # SSD TRIM through the mapping
            content = {
              type = "btrfs";
              extraArgs = [ "-f" ];
              # Each subvolume and where it is mounted, all with the same options.
              subvolumes = builtins.mapAttrs (_: mountpoint: {
                inherit mountpoint;
                mountOptions = [ "compress=zstd" "noatime" ];
              }) {
                "/root" = "/";
                "/root/.snapshots" = "/.snapshots";
                "/home" = "/home";
                "/home/.snapshots" = "/home/.snapshots";
                "/nix" = "/nix";
                "/log" = "/var/log";
              };
            };
          };
        };
      };
    };
  };
}
