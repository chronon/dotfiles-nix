{
  description = "NixOS and Home Manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cloudflare-skills = {
      url = "github:cloudflare/skills";
      flake = false;
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      cloudflare-skills,
      rex,
      ...
    }:
    let
      username = "chronon";

      hosts = {
        kanzi = "aarch64-darwin";
        kaxair = "x86_64-linux";
        dev-main = "aarch64-linux";
        dev-nix = "aarch64-linux";
      };

      mkHomeConfiguration =
        hostname: system:
        let
          hostModule =
            if nixpkgs.lib.hasPrefix "dev-" hostname then
              ./home-manager/hosts/dev
            else
              ./home-manager/hosts/${hostname};
          homeDirectory =
            if nixpkgs.lib.hasSuffix "-darwin" system then "/Users/${username}" else "/home/${username}";
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          extraSpecialArgs = {
            inherit cloudflare-skills rex hostname;
            dotfiles = "${homeDirectory}/dotfiles";
          };
          modules = [
            hostModule
            { home = { inherit username homeDirectory; }; }
          ];
        };
    in
    {
      homeConfigurations = nixpkgs.lib.mapAttrs' (
        hostname: system:
        nixpkgs.lib.nameValuePair "${username}@${hostname}" (mkHomeConfiguration hostname system)
      ) hosts;

      nixosConfigurations.kaxair = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit username; };
        modules = [ ./nixos/kaxair/configuration.nix ];
      };

      nixosConfigurations.dev-nix = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit username; };
        modules = [
          ./nixos/dev
          { networking.hostName = "dev-nix"; }
        ];
      };
    };
}
