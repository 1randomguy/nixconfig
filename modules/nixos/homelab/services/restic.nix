{
  flake.nixosModules.restic =
    { lib, config, pkgs, ... }:
    let
      cfg = config.homelab.services.restic;
      pgBackupLocation = "/var/backup/postgresql";
      pgBackupEnable = ((config.services.postgresqlBackup.databases or [ ]) != [ ]);
      backupDirs = cfg.backupDirs ++ lib.optionals pgBackupEnable [ pgBackupLocation ];
    in
    {
      config = lib.mkIf (backupDirs != [ ]) (
        lib.mkMerge [
          {
            environment.systemPackages = [ pkgs.restic ];
            sops.secrets.restic = {
              sopsFile = ../../../../secrets/chopper/restic.json;
              format = "json";
              key = "value";
            };
            users.groups.share = {
              gid = 500;
            };
            users.users.share = {
              uid = 500;
              isSystemUser = true;
              group = "share";
              extraGroups = [
                "video"
                "render"
                "media"
              ];
            };

            services.postgresqlBackup = lib.mkIf pgBackupEnable {
              enable = true;
              startAt = "*-*-* 02:00:00"; # Daily at 2 AM
              location = pgBackupLocation;
            };
          }
          (lib.mkIf cfg.local.enable {
            systemd.tmpfiles.rules = [
              "d ${cfg.local.targetDir} 0770 share share - -"
            ];

            services.restic.backups = {
              appdata-local = {
                timerConfig = {
                  OnCalendar = "*-*-* 03:00:00"; # 1 hour after the postgresql backup
                  Persistent = true;
                };
                repository = cfg.local.targetDir;
                initialize = true;
                passwordFile = config.sops.secrets.restic.path;
                pruneOpts = [
                  "--keep-daily 7"
                  "--keep-weekly 5"
                  "--keep-monthly 12"
                ];
                exclude = cfg.exclude;
                paths = backupDirs;
              };
            };
          })
          (lib.mkIf cfg.backblazeb2.enable {
            sops.secrets.backblazeb2 = {
              sopsFile = ../../../../secrets/chopper/backblazeb2.env;
              format = "dotenv";
              key = "";
            };

            services.restic.backups = {
              appdata-s3 = {
                timerConfig = {
                  #OnCalendar = "Sun *-*-* 06:00:00";
                  OnCalendar = "*-*-* 03:00:00"; # 1 hour after the postgresql backup
                  Persistent = true;
                };
                environmentFile = config.sops.secrets.backblazeb2.path;
                repository = "s3:s3.eu-central-003.backblazeb2.com/3YLELy";
                initialize = true;
                passwordFile = config.sops.secrets.restic.path;
                pruneOpts = [
                  "--keep-daily 1"
                  "--keep-weekly 3"
                  "--keep-monthly 5"
                ];
                exclude = cfg.exclude;
                paths = backupDirs;
              };
            };
          })
        ]
      );
    };
}
