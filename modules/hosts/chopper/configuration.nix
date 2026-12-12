{ self, inputs, ... }:
{
  flake.nixosModules.chopperConfiguration =
    { pkgs, lib, ... }:

    {
      imports = [
        # Include the results of the hardware scan.
        self.nixosModules.chopperHardware

        self.nixosModules.common
        self.nixosModules.shell

        # disko
        inputs.disko.nixosModules.disko
        self.diskoConfigurations.chopper

        self.nixosModules.syncthing
        # homelab services
        self.nixosModules.homelab
        self.nixosModules.ntfy
        self.nixosModules.nginx
        self.nixosModules.restic
        self.nixosModules.ddns-updater
        self.nixosModules.authelia
        self.nixosModules.blocky
        self.nixosModules.immich
        self.nixosModules.immich-auto-stacker
        self.nixosModules.immich-public-proxy
        self.nixosModules.gonic
        self.nixosModules.tinysub
        self.nixosModules.nextcloud
        self.nixosModules.bentopdf
        self.nixosModules.paperless
        self.nixosModules.samba
        self.nixosModules.zola
        # TODO: relogin/setup
        # self.nixosModules.crowdsec
      ];

      # PQ age host key for sops-nix boot-time decryption (see common for policy)
      sops.age.keyFile = "/var/lib/sops-nix/age.key";

      homelab.baseDomain = "shimagumo.party";
      homelab.services.restic = {
        local.enable = true;
        local.targetDir = "/external/restic";
        backblazeb2.enable = true;
      };
      # Keep immich originals/library on the hddpool dataset
      homelab.services.immich.mediaPath = "/var/lib/immich-media";
      homelab.notify.storage = {
        threshold = 90;
        pools = [
          "rpool"
          "hddpool"
        ];
        paths = [ "/external" ];
        mounts = [
          "/external"
          "/public"
          "/var/lib/immich-media"
        ];
      };
      homelab.services.samba = {
        directory = "/public";
      };
      homelab.services.zola = {
        sourceOwner = "bene";
        sourceDir = "/home/bene/blog";
      };

      services.syncthing.settings = {
        devices = {
          sanji = {
            id = "AXDGEOG-AB6ZMDK-OUL7GYN-O4KRBSK-I5GRXXC-IWJUAIY-HF3E3HN-D2GTDQB";
          };
        };
        folders = {
          "Music" = {
            path = "/public/Music";
            devices = [
              "sanji"
            ];
          };
        };
      };

      networking.hostName = "chopper"; # Define your hostname.
      networking.hostId = "8425e349"; # for zfs

      services.tailscale = {
        # Exit node + subnet router.
        useRoutingFeatures = "server";
        openFirewall = true;
        extraSetFlags = [
          "--advertise-routes=192.168.178.2/32"
          "--advertise-exit-node"
        ];
      };

      # Tailscale's recommended offloads for Linux subnet routers / exit nodes.
      systemd.services.tailscale-ethtool = {
        description = "Enable UDP GRO forwarding for Tailscale exit node";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          ${pkgs.ethtool}/bin/ethtool -K enp1s0 rx-udp-gro-forwarding on rx-gro-list off || true
        '';
      };

      fileSystems."/external" = {
        device = "/dev/disk/by-uuid/a6b4a1b9-1a9b-47d4-b07a-e9fd9d25fe0a";
        fsType = "ext4";
      };
      # Ensure the subdirectories exist on the dataset before mounting
      boot.zfs.forceImportRoot = false;
      environment.enableAllTerminfo = true;

      fileSystems."/public/archive".depends = [ "/public" ];

      networking.useNetworkd = true;
      systemd.network.enable = true;
      systemd.network.networks."eth" = {
        matchConfig.Name = "enp1s0";
        networkConfig = {
          DHCP = "ipv4";
          # Enable SLAAC/Router Advertisements globally for this interface
          IPv6AcceptRA = true;
          IPv6PrivacyExtensions = "no";
        };
        dhcpV4Config = {
          ClientIdentifier = "mac";
        };
        # Configure the specific behavior of those Router Advertisements
        ipv6AcceptRAConfig = {
          Token = "::10";
        };
      };

      # Use the systemd-boot EFI boot loader.
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      # Power saving settings:
      powerManagement.powertop.enable = true;
      powerManagement.scsiLinkPolicy = "med_power_with_dipm";

      systemd.services.powertop-overrides = {
        description = "Override PowerTOP auto-tune for sda and ethernet";
        after = [ "powertop.service" ];
        wantedBy = [ "powertop.service" ];
        script = ''
          # Apply hdparm to wd blue (Disable APM head-parking & set 30min spindown)
          DISK_ID="/dev/disk/by-id/ata-WDC_WD10EZEX-22MFCA0_WD-WCC6Y0ZKV7S1"
          if [ -e "$DISK_ID" ]; then
            ${lib.getExe pkgs.hdparm} -B 255 "$DISK_ID"
            ${lib.getExe pkgs.hdparm} -S 241 "$DISK_ID"

            # Keep sda Runtime PM on 'Bad' to avoid PowerTOP conflicts
            SYS_PATH=$(readlink -f "$DISK_ID" | sed 's|/dev/||')
            if [ -e "/sys/block/$SYS_PATH/device/power/control" ]; then
              echo "on" > "/sys/block/$SYS_PATH/device/power/control"
            fi
          fi

          # Disable Runtime PM for Intel I226-V Ethernet (Force 'Bad' in PowerTOP)
          # Finds any Intel I226-V PCI network device automatically
          for dev in /sys/bus/pci/drivers/igc/*; do
            if [ -e "$dev/power/control" ]; then
              echo "on" > "$dev/power/control"
            fi
          done
        '';
      };

      # Define a user account. Don't forget to set a password with ‘passwd’.
      users.users.bene = {
        isNormalUser = true;
        extraGroups = [
          "wheel"
          "media"
        ]; # Enable ‘sudo’ for the user.
        hashedPassword = "$y$j9T$ZyKt7oLGpWR1x73ksSQ681$.BlXrMVAHUnzO4NUFE/IqWj46z17XM55uhv9Aecgkx7"; # make hash with mkpasswd
        openssh.authorizedKeys.keys = [
          "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA0Vk21wiTPHTRwGFXn9HzVHTrhXGp6tD++Y6CTRrHl8s/RGL4uDie50/w2hrKC0xA+FDaof2sXRfzHVQk3gclbF9P/06Fyn2NshcCCV/yuFQcUbdJCTSaBRBdRP10XbYo8vt1jiSPsRNljyS4hfaK67Mbj7JZ3T50GyvESt3zAXzvjKM4sCV031Rz0dSJyvnZwK7yxqiBI7otIEtLavEQyIC1ZVd96+EpPJWqkW3QhGDCQVfkybTBit9y8Q61LSBzG8Yj/Y0o/ombxtBr4nihyxqbevOvjXMCzMttlZxmzu5vSGuiKop0m5uMkIoeHx+0CXkwsUIkKZOminsBz0yS4Ln9P41LmIt6c6pf5qMJ4V63BEubqEu5eQbWrF/tZeCja6bPFvGiwJj2QDSyNdQ7et/sUkT4IOlywAYiQviupCmx3TqzWj4DNC+TQpgCIT8z50K3zZDd6BxExQf2qduyMmJ+evZk3fcb3KsLtJ4HFh84I0a6Vrv3HYlT8sktWGK276HqGhTxbhte63XnSmrOjQ3jcz9i8UeDxLd+EQquwKErthy3ChEaKEtVW8kII+V32rwAns6yepYjd2U9yhmZjfANW9Xy0G75LqF3PxzIGQIb2MG9cgicNqqpNnGuzvFzpwEu66IdcEJHmqnbcfkyu4PZ9IMeLPu2IACNP2mJjouv8Rn6IOVrQO+WmLLEJ/yOqUDybzm/w8K0T1f05rnxr4rl1LcZeCqr+wqqiMu+slBWoCq3kMMlRVWl73/UvkqunIQw7Evc8bJl5jzimg35wCAhS6+nODsLojWR4rh3vL9EZ+Xg3uJvM3p3mRXjpj83/2UXJfZwtABKFtfq4+dAVzNMOeKozA/tI1ODvnMtvx1luxf0YSoM7KvqxBq5MgA3KR7SO1/atSsup4v06gWTNMkTLxGZfpUSqBZWKPUPpxxA6EvS8RQ1OZJQ3E5RwvH8Uw/Gv9/zpFaSuzm7jps1VnjyYPgFrqIucjLcdZ8BHC4wDbooeiLIrOcXAL9RCilluqsNgppN1whx38J+GpLY7rp2B99Ey2aN83QzNNtuUT8P5b3smqOxl+iHfBV9bzZ3i2yN1VIdsF4bPkVrBl+8cri1EvWmPjWDbe761IISUS8u+HR2xMCsFM9P694xj+Zk2iC4BVYYLap97HONPvxa9/n0Tp4E/K2KO0cMqPYU2jqB3BObvzonEvrs2O+iz05XWnxhWD86NjbRdy+lfhRDCDkpW6qKst5n92tNhVFeHLO/bH7J5NQPHuxn2MYoNAjFodvGPELipzsjEMVBxkjYUeULa90B0PDYwUl8i6qFrR+akJYHAtR6F7eBfN7BKDOLyzYiSdtjkndNpk4/Oz4oa7LfGdGs0abo2JlOJA2K3UZdp3Dr6dB97rnTA2d8sGhiQN4awJpBheLgQ8aL2E+90eEIVyAF5TomuUR5SFRj42yObMvGnzgzE/qnyUi8kWUyeJNUM04LqJQLw+CMRPjlMvasjUflTE4jBc/lw28Q2S/4V1RJ036NIGyy+gb1C1A+h8Ik9MmKgcknbQz6LM9f+5xMJwT+zXBpI8qmXO6BdPAmYKWCobJW3BHdNJWFrXO3paJv63IoCKDp+ugYraR/lIEeoM8swJ4OAnXB/xXSadRJCXt++aPOR99GLv1ZFUVqIfYIBf4/Fd8dMNxnnAdihWD3IDEFu3mILhkzNKMpA/nZ4F48aKq0SYqlgvpgnbNstV0QDClpHwqUluGzzS3HtqNOi6qxEQm0MAI1CVoC7kONAYkjOPxgFqKCoJa42GR0 bene@sanji"
        ];
      };

      # Create media group
      users.groups.media = {
        gid = 505;
      };

      users.users.root.hashedPassword = "!"; # Locks the password field for root

      # List packages installed in system profile. To search, run:
      # $ nix search wget
      environment.systemPackages = with pkgs; [
        powertop
        htop
        smartmontools
      ];

      # List services that you want to enable:
      programs.mosh.enable = true;
      services.vnstat.enable = true;
      services.smartd = {
        enable = true;
        notifications.wall.enable = true;
      };

      system.stateVersion = "24.11"; # Did you read the comment?
    };
}
