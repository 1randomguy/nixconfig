{ self, inputs, sharedNixpkgsConfig, ... }:
{
  # Desktop
  flake.nixosConfigurations.desktop = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      sharedNixpkgsConfig
      self.nixosModules.desktopConfiguration
      inputs.sops-nix.nixosModules.sops
      inputs.hjem.nixosModules.default
    ];
  };
}
