{
  description = "locker flockig";

  inputs = {
    #nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    #nixpkgs.url = "/home/bene/nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    wrapper-modules = {
      url = "github:BirdeeHub/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvim-plugins-lze = {
      url = "github:BirdeeHub/lze";
      flake = false;
    };
    nvim-plugins-lzextras = {
      url = "github:BirdeeHub/lzextras";
      flake = false;
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.7.0";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    mosaicwm = {
      url = "github:CleoMenezesJr/MosaicWM";
      flake = false;
    };
    crowdsec-pr.url = "github:TornaxO7/nixpkgs/crowdsec";
    gd-tools.url = "github:1randomguy/gd-tools-flake";
    ashell.url = "github:MalpenZibo/ashell";
    layernotes.url = "github:1randomguy/layernotes";
    tinysub = {
      url = "git+https://tangled.org/devins.page/tinysub";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jail-nix.url = "sourcehut:~alexdavid/jail.nix";
    fullscreen-niri.url = "github:1randomguy/fullscreen-niri";
    flint.url = "github:1randomguy/flint";
  };

  # outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
  outputs =
    inputs:
    let
      myNixpkgsConfig = {
        allowUnfree = true;
        permittedInsecurePackages = [
          #"libsoup-2.74.3"
          "electron-39.8.10"
        ];
      };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ]; # add "aarch64-linux" etc if needed
      _module.args.sharedNixpkgsConfig = {
        nixpkgs.config = myNixpkgsConfig;
      };
      imports = [
        inputs.disko.flakeModule
        (inputs.import-tree ./modules)
      ];
      perSystem =
        { system, ... }:
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config = myNixpkgsConfig;
          };
        };
    };

  # outputs =
  #   inputs@{
  #     self,
  #     nixpkgs,
  #     wrappers,
  #     home-manager,
  #     disko,
  #     agenix,
  #     lanzaboote,
  #     ...
  #   }:
  #   let
  #     system = "x86_64-linux";
  #     pkgs = import nixpkgs {
  #       inherit system;
  #       config.allowUnfree = true;
  #       config.permittedInsecurePackages = [
  #         #"libsoup-2.74.3"
  #       ];
  #     };
  #     forAllSystems = nixpkgs.lib.genAttrs nixpkgs.lib.platforms.all;
  #     nvimModule = nixpkgs.lib.modules.importApply ./modules/neovim/module.nix inputs;
  #     nvimWrapper = wrappers.lib.evalModule nvimModule;
  #   in
  #   {
  #     # This exposes the standalone package for `nix run .#nvim-test`
  #     packages = forAllSystems (
  #       system:
  #       let
  #         pkgs = import nixpkgs { inherit system; };
  #       in
  #       {
  #         neovim = nvimWrapper.config.wrap { inherit pkgs; };
  #       }
  #     );
  #
  #     # This creates a NixOS module
  #     nixosModules.neovim = wrappers.lib.mkInstallModule {
  #       name = "neovim"; # When you use this, the option will be `wrappers.neovim.enable = true`
  #       value = nvimModule;
  #     };
  #     # This creates a Home Manager module
  #     homeManagerModules.neovim = wrappers.lib.mkInstallModule {
  #       name = "neovim"; # The option will be: wrappers.neovim.enable = true;
  #       # just import in the home.nix and then enable, no need to modify the modules in here:
  #       # imports = [
  #       #   self.homeManagerModules.neovim
  #       # ];
  #       value = nvimModule;
  #       path = [
  #         "home"
  #         "packages"
  #       ];
  #     };
  #
  #     # Dell Inspiron 13
  #     nixosConfigurations.inspiron13 = nixpkgs.lib.nixosSystem {
  #       specialArgs = {
  #         inherit system inputs;
  #       };
  #       modules = [
  #         {
  #           imports = [ nixpkgs.nixosModules.readOnlyPkgs ];
  #           nixpkgs.pkgs = pkgs;
  #         }
  #         ./hosts/inspiron13/configuration.nix
  #         agenix.nixosModules.default
  #         home-manager.nixosModules.home-manager
  #         {
  #           home-manager.extraSpecialArgs = { inherit inputs; };
  #           home-manager.useGlobalPkgs = true;
  #           home-manager.useUserPackages = true;
  #           home-manager.users.bene = import ./hosts/inspiron13/home.nix;
  #         }
  #       ];
  #     };
  #     # WSL
  #     homeConfigurations.wsl = home-manager.lib.homeManagerConfiguration {
  #       inherit pkgs;
  #       extraSpecialArgs = { inherit inputs; };
  #       modules = [ ./hosts/wsl/home.nix ];
  #     };
  #     # WSL-work
  #     homeConfigurations.bene = home-manager.lib.homeManagerConfiguration {
  #       inherit pkgs;
  #       extraSpecialArgs = { inherit inputs; };
  #       modules = [ ./hosts/wsl-work/home.nix ];
  #     };
  #   };
}
