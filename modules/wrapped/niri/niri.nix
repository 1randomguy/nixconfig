{
  inputs,
  self,
  ...
}:
{
  perSystem = { pkgs, ... }:
    let
      # HDR is not upstream yet; Niri and Smithay must use matching forks.
      # https://github.com/niri-wm/niri/discussions/1128
      niriSource = pkgs.fetchFromGitHub {
        owner = "dividebysandwich";
        repo = "niri";
        rev = "2516a83b3eef5f3a766af5113244357a11e255a6"; # hdr-smithay-master
        hash = "sha256-Y8X2bTuboCAQ9E67ri9kTMkzBYU+1o3iCHCOVWctxLo=";
      };
      smithaySource = pkgs.fetchFromGitHub {
        owner = "dividebysandwich";
        repo = "smithay";
        rev = "57c805c8e6d0b34601b07d89053b376905008d8a"; # ds-hdr-master
        hash = "sha256-sYvo5fPPrf6y2vFI8TbgTfTfNxeVEmzTB+BrqGS7l8o=";
      };
      hdrPackage = pkgs.niri.overrideAttrs (final: old: {
        src = pkgs.runCommand "niri-hdr-source" { } ''
          cp -R ${niriSource} $out
          chmod -R u+w $out
          cp -R ${smithaySource} $out/smithay
          substituteInPlace $out/Cargo.toml \
            --replace-fail '../smithay' 'smithay'
        '';
        cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
          inherit (final) src;
          hash = "sha256-/XGi9SRWfCBQLY+O7004gGeKYgeoShz95axXOd2EZjU=";
        };
        env = old.env // { NIRI_BUILD_COMMIT = "2516a83-hdr"; };
      });
      wrapNiri = package: extraConfig: inputs.wrapper-modules.wrappers.niri.wrap {
        inherit pkgs package;
        # Niri uses the first matching output block, so put panel-specific settings first.
        "config.kdl".content = extraConfig + builtins.readFile ./config.kdl;
      };
    in
    {
      packages.niri = wrapNiri pkgs.niri "";
      packages.niri-hdr = wrapNiri hdrPackage ''

        // Sanji's internal OLED panel. SDR white is 203 cd/m² in HDR mode.
        output "Samsung Display Corp. ATNA53JB01-0  Unknown" {
            scale 2
            position x=1920 y=0
            hdr mode="on" {
                reference-luminance 203
            }
        }
      '';
    };
}
