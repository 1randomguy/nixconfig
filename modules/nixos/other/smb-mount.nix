{
  flake.nixosModules.smb-mount =
    {
      pkgs,
      config,
      ...
    }:
    {
      environment.systemPackages = [ pkgs.cifs-utils ];

      # Stored as native dotenv (whole file), NOT ini: sops' ini emitter
      # writes "key = value" with spaces, which mount.cifs' credentials
      # parser does not accept. Dotenv emits exact "key=value" lines.
      sops.secrets.smb-secrets = {
        sopsFile = ../../../secrets/sanji/smb_secrets.env;
        format = "dotenv";
        key = "";
      };

      fileSystems."/mnt/share" = {
        device = "//192.168.178.2/data";
        fsType = "cifs";
        options = [
          # Automatically mounts on first folder access, unmounts when idle
          "x-systemd.automount"
          "noauto"
          "x-systemd.idle-timeout=60"

          # Prevents boot hangs if network is unavailable
          "_netdev"
          "nofail"

          # Permissions and credentials
          "credentials=${config.sops.secrets.smb-secrets.path}"
          "uid=1000"
          "gid=100"
          "file_mode=0770"
          "dir_mode=0770"
        ];
      };
    };
}
