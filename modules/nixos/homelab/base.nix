{
  flake.nixosModules.homelab =
    {
      config,
      lib,
      ...
    }:
    {
      services.nohang.configPath = "basic";

      networking.firewall.enable = true;
      networking.firewall.allowPing = true;
      networking.firewall.trustedInterfaces = [
        "docker0"
      ];
      networking.firewall.allowedTCPPorts = [
        80
        443
      ];

      services.postgresql.enable = true;

      homelab.services.restic.backupDirs = [
        "/var/lib/tailscale"
      ] ++ lib.optionals config.services.openssh.enable (
        lib.concatMap (key: [ key.path "${key.path}.pub" ]) config.services.openssh.hostKeys
      ) ++ lib.optionals (config.sops.age.keyFile != null) [
        # Convenience copy of the sops host key (see common.nix). The repo
        # already contains the service data it protects, and the restic
        # password is backed up independently, so this adds no real exposure
        # and removes a manual restore step. The admin key remains the
        # ultimate recovery path.
        config.sops.age.keyFile
      ];

      system.autoUpgrade = {
        enable = true;
        flake = "github:1randomguy/nixconfig#${config.networking.hostName}";
        dates = "06:00";
        flags = [
          "--refresh"
          "--no-write-lock-file"
        ];
        allowReboot = true;
      };

      sops.secrets.porkbun = {
        sopsFile = ../../../secrets/chopper/porkbun.env;
        format = "dotenv";
        key = "";
      };

      security.acme = {
        acceptTerms = true;
        defaults = {
          email = "bblomberg123@gmail.com";
          dnsProvider = "porkbun";
          dnsResolver = "1.1.1.1:53";
          keyType = "ec384";
          environmentFile = config.sops.secrets.porkbun.path;
        };
      };
    };
}
