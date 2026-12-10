{ self, inputs, ... }:
{
  flake.nixosModules.desktopConfiguration =
    { pkgs, config, ... }:
    {
      imports = [
        # Include the results of the hardware scan.
        self.nixosModules.desktopHardware

        self.nixosModules.common
        self.nixosModules.shell

        # self.nixosModules.common-desktop
        # self.nixosModules.gnome
        # self.nixosModules.niri
        # self.nixosModules.ashell
        # self.nixosModules.vicinae

        # self.nixosModules.base-apps
        # self.nixosModules.extra-apps
        # self.nixosModules.image-editing
        # self.nixosModules.latex
        #
        self.nixosModules.compat
        # self.nixosModules.fonts
        self.nixosModules.master-thesis
        self.nixosModules.ai-jail
        # self.nixosModules.uni-vpn
        # self.nixosModules.games
        #
        # # self.nixosModules.nfs-mount
        # self.nixosModules.vbox
        # self.nixosModules.docker
      ];

      # services.flatpak.enable = true;
      # games.steam.enable = true;
      # services.xserver.videoDrivers = [ "nvidia" ];
      # hardware.nvidia = {
      #   modesetting.enable = true;
      #   powerManagement.enable = false;
      #   powerManagement.finegrained = false;
      #   open = false;
      #   nvidiaSettings = true;
      #   package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
      # };

      fileSystems."/home/bene/extra-storage" = {
        device = "/dev/disk/by-label/extra-storage";
        fsType = "ext4";
      };
      swapDevices = [
        {
          device = "/var/lib/swapfile";
          size = 32 * 1024; # GiB
          options = [ "discard" ];
          priority = 200;
        }
      ];

      # Open the UDP port for the magic packet inside your network
      networking.firewall.allowedUDPPorts = [ 9 ];
      # Systemd service to ensure wowlan is enabled on boot
      systemd.services.wake-on-wlan = {
        description = "Enable Wake-on-Wireless-LAN (WoWLAN)";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        requires = [ "network.target" ];

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # Note: Adjust phy0 if your command above returned a different number
          ExecStart = "${pkgs.iw}/bin/iw phy phy0 wowlan enable magic-packet";
        };
      };

      boot.extraModprobeConfig = ''
        options snd_hda_intel snoop=0 power_save=0
      '';

      # Use the systemd-boot EFI boot loader.
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;
      boot.loader.efi.efiSysMountPoint = "/efi";
      boot.loader.systemd-boot.xbootldrMountPoint = "/boot";

      #nixpkgs.config.allowUnfree = true;

      # hardware.graphics.enable = true;

      networking.hostName = "desktop"; # Define your hostname.

      environment.systemPackages = with pkgs; [
        inputs.agenix.packages."${stdenv.hostPlatform.system}".default
      ];

      # Define a user account. Don't forget to set a password with ‘passwd’.
      users.users.bene = {
        description = "Benedikt von Blomberg";
        isNormalUser = true;
        extraGroups = [
          "wheel"
          "podman"
          "docker"
          "cdrom"
        ]; # Enable ‘sudo’ for the user.
        openssh.authorizedKeys.keys = [
          "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA0Vk21wiTPHTRwGFXn9HzVHTrhXGp6tD++Y6CTRrHl8s/RGL4uDie50/w2hrKC0xA+FDaof2sXRfzHVQk3gclbF9P/06Fyn2NshcCCV/yuFQcUbdJCTSaBRBdRP10XbYo8vt1jiSPsRNljyS4hfaK67Mbj7JZ3T50GyvESt3zAXzvjKM4sCV031Rz0dSJyvnZwK7yxqiBI7otIEtLavEQyIC1ZVd96+EpPJWqkW3QhGDCQVfkybTBit9y8Q61LSBzG8Yj/Y0o/ombxtBr4nihyxqbevOvjXMCzMttlZxmzu5vSGuiKop0m5uMkIoeHx+0CXkwsUIkKZOminsBz0yS4Ln9P41LmIt6c6pf5qMJ4V63BEubqEu5eQbWrF/tZeCja6bPFvGiwJj2QDSyNdQ7et/sUkT4IOlywAYiQviupCmx3TqzWj4DNC+TQpgCIT8z50K3zZDd6BxExQf2qduyMmJ+evZk3fcb3KsLtJ4HFh84I0a6Vrv3HYlT8sktWGK276HqGhTxbhte63XnSmrOjQ3jcz9i8UeDxLd+EQquwKErthy3ChEaKEtVW8kII+V32rwAns6yepYjd2U9yhmZjfANW9Xy0G75LqF3PxzIGQIb2MG9cgicNqqpNnGuzvFzpwEu66IdcEJHmqnbcfkyu4PZ9IMeLPu2IACNP2mJjouv8Rn6IOVrQO+WmLLEJ/yOqUDybzm/w8K0T1f05rnxr4rl1LcZeCqr+wqqiMu+slBWoCq3kMMlRVWl73/UvkqunIQw7Evc8bJl5jzimg35wCAhS6+nODsLojWR4rh3vL9EZ+Xg3uJvM3p3mRXjpj83/2UXJfZwtABKFtfq4+dAVzNMOeKozA/tI1ODvnMtvx1luxf0YSoM7KvqxBq5MgA3KR7SO1/atSsup4v06gWTNMkTLxGZfpUSqBZWKPUPpxxA6EvS8RQ1OZJQ3E5RwvH8Uw/Gv9/zpFaSuzm7jps1VnjyYPgFrqIucjLcdZ8BHC4wDbooeiLIrOcXAL9RCilluqsNgppN1whx38J+GpLY7rp2B99Ey2aN83QzNNtuUT8P5b3smqOxl+iHfBV9bzZ3i2yN1VIdsF4bPkVrBl+8cri1EvWmPjWDbe761IISUS8u+HR2xMCsFM9P694xj+Zk2iC4BVYYLap97HONPvxa9/n0Tp4E/K2KO0cMqPYU2jqB3BObvzonEvrs2O+iz05XWnxhWD86NjbRdy+lfhRDCDkpW6qKst5n92tNhVFeHLO/bH7J5NQPHuxn2MYoNAjFodvGPELipzsjEMVBxkjYUeULa90B0PDYwUl8i6qFrR+akJYHAtR6F7eBfN7BKDOLyzYiSdtjkndNpk4/Oz4oa7LfGdGs0abo2JlOJA2K3UZdp3Dr6dB97rnTA2d8sGhiQN4awJpBheLgQ8aL2E+90eEIVyAF5TomuUR5SFRj42yObMvGnzgzE/qnyUi8kWUyeJNUM04LqJQLw+CMRPjlMvasjUflTE4jBc/lw28Q2S/4V1RJ036NIGyy+gb1C1A+h8Ik9MmKgcknbQz6LM9f+5xMJwT+zXBpI8qmXO6BdPAmYKWCobJW3BHdNJWFrXO3paJv63IoCKDp+ugYraR/lIEeoM8swJ4OAnXB/xXSadRJCXt++aPOR99GLv1ZFUVqIfYIBf4/Fd8dMNxnnAdihWD3IDEFu3mILhkzNKMpA/nZ4F48aKq0SYqlgvpgnbNstV0QDClpHwqUluGzzS3HtqNOi6qxEQm0MAI1CVoC7kONAYkjOPxgFqKCoJa42GR0 bene@sanji"
        ];
      };

      system.stateVersion = "24.11"; # Did you read the comment?
    };
}
