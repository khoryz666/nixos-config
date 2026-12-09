# Disk layout. disko partitions, encrypts, formats and mounts this at install
# time, and it also supplies fileSystems."/" and "/boot".
# by-id survives kernel renames. disko asks for the LUKS passphrase at install
# and the initrd asks for it at every boot.
# btrfs subvolumes keep /home and /nix out of root snapshots. The nested
# .snapshots subvolumes are where snapper keeps its snapshots (host default.nix).
{
  disko.devices.disk.main = {
    device = "/dev/disk/by-id/nvme-SKHynix_HFM512GD3HX015N_FNB1N579412001J6A";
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
