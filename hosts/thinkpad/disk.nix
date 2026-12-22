# Disk layout. disko partitions, encrypts, formats and mounts this at install
# time, and it also supplies fileSystems."/" and "/boot".
# The install reads this path: /dev/nvme0n1 on any ThinkPad with one NVMe SSD.
# Older ThinkPads with a SATA SSD use /dev/sda; check with `lsblk`.
# bin/install.sh asks for the LUKS passphrase and fills in the device and a
# passwordFile in a temporary copy; the initrd asks for it at every boot.
# btrfs subvolumes keep /home and /nix out of root snapshots. The nested
# .snapshots subvolumes are where snapper keeps its snapshots (host default.nix).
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
              subvolumes = {
                "/root" = {
                  mountpoint = "/";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/root/.snapshots" = {
                  mountpoint = "/.snapshots";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/home" = {
                  mountpoint = "/home";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/home/.snapshots" = {
                  mountpoint = "/home/.snapshots";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/nix" = {
                  mountpoint = "/nix";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/log" = {
                  mountpoint = "/var/log";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
              };
            };
          };
        };
      };
    };
  };
}
