{ ... }:
{
  flake.nixosModules.sanjiCamera =
    { pkgs, ... }:
    {
      nixpkgs.overlays = [
        (
          final: prev: {
            libcamera-imx471 = prev.libcamera.overrideAttrs (old: {
              # libcamera 0.8 includes IMX471 support and the software ISP
              # statistics normalization fix. Keep only the camera's tuning.
              postInstall = (old.postInstall or "") + ''
                install -Dm644 ${./imx471.yaml} $out/share/libcamera/ipa/softisp/imx471.yaml
              '';
            });

            snapshot = prev.snapshot.override {
              libcamera = final.libcamera-imx471;
            };
          }
        )
      ];

      boot.kernelModules = [
        "imx471"
        "ipu-bridge"
      ];

      environment.systemPackages = [ pkgs.libcamera-imx471 ];

      services.pipewire = {
        package = pkgs.pipewire.override { libcamera = pkgs.libcamera-imx471; };
        wireplumber.package = pkgs.wireplumber.override {
          pipewire = pkgs.pipewire.override { libcamera = pkgs.libcamera-imx471; };
        };
      };
    };
}
