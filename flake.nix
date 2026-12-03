{
  description = "NixOS configuration";
  nixConfig = {
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    # home-manager, used for managing user configuration
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      # The `follows` keyword in inputs is used for inheritance.
      # Here, `inputs.nixpkgs` of home-manager is kept consistent with
      # the `inputs.nixpkgs` of the current flake,
      # to avoid problems caused by different versions of nixpkgs.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # nix-darwin for macOS system management
    darwin = {
      url = "github:lnl7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    t3-pstack = {
      url = "github:chhoumann/t3-pstack/d444bf1dcdff271278b0c3bd35033f7065e047ba";
      flake = false;
    };
    llm-agents.url = "github:numtide/llm-agents.nix";
    grok-bot = {
      url = "github:jordangarrison/grok-bot-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    ghostty.url = "github:ghostty-org/ghostty";
    niri.url = "github:sodiboo/niri-flake";
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    fmcal.url = "github:MichaelVessia/fmcal";
    # Hex builds Linux only; flomac installs the Homebrew cask.
    hex = {
      url = "github:anomalyco/hex";
      # Hex needs the system's glibc to find a Vulkan adapter.
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    paperless-cli.url = "github:MichaelVessia/paperless-cli";
    subq.url = "github:MichaelVessia/subq";
    worktrunk = {
      url = "github:max-sixty/worktrunk";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Private PQ-encrypted SOPS secrets repo. Kept out of outputs destructuring
    # and omitted from dev-machine so unauthenticated EC2 first boot still works.
    nixos-secrets = {
      url = "git+ssh://git@github.com/MichaelVessia/nixos-secrets.git?ref=main";
      flake = false;
    };
    agent-skills-nix = {
      url = "github:Kyure-A/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    self,
    nixpkgs,
    nixpkgs-unstable,
    home-manager,
    darwin,
    llm-agents,
    nvf,
    nixos-hardware,
    ghostty,
    niri,
    dms,
    sops-nix,
    agent-skills-nix,
    deploy-rs,
    disko,
    ...
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    pkgs-unstable = nixpkgs-unstable.legacyPackages.${system};

    forAllSystems = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-darwin"];
  in {
    devShells = forAllSystems (system: {
      default = let
        pkgs = nixpkgs.legacyPackages.${system};
      in
        pkgs.mkShell {
          packages = with pkgs; [
            alejandra
            deploy-rs.packages.${system}.default
            lefthook
            sops
            age
            ssh-to-age
          ];
          shellHook = ''
            lefthook install
          '';
        };
    });

    nixosConfigurations = {
      framework13 = let
        username = "michaelvessia";
        specialArgs = {
          inherit username;
          inherit inputs;
          inherit pkgs-unstable;
          enableHomelabSkills = true;
        };
      in
        nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          system = "x86_64-linux";

          modules = [
            ./hosts/framework13/default.nix
            ./modules/secrets

            nixos-hardware.nixosModules.framework-12th-gen-intel
            sops-nix.nixosModules.sops

            # make home-manager as a module of nixos
            # so that home-manager configuration will be deployed automatically when executing `nixos-rebuild switch`
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                niri.homeModules.niri
                dms.homeModules.dank-material-shell
                dms.homeModules.niri
                inputs.worktrunk.homeModules.default
              ];

              home-manager.extraSpecialArgs = inputs // specialArgs;
              home-manager.users.${username} = import ./users/${username}/home.nix;

              # Optionally, use home-manager.extraSpecialArgs to pass arguments to home.nix
            }
          ];
        };

      forge = let
        username = "michaelvessia";
        specialArgs = {
          inherit username inputs pkgs-unstable;
          enableHomelabSkills = true;
        };
      in
        nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          system = "x86_64-linux";
          modules = [
            ./hosts/forge
            ./modules/secrets
            sops-nix.nixosModules.sops
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                niri.homeModules.niri
                dms.homeModules.dank-material-shell
                dms.homeModules.niri
                inputs.worktrunk.homeModules.default
              ];
              home-manager.extraSpecialArgs = inputs // specialArgs;
              home-manager.users.${username} = import ./users/${username}/home.nix;
            }
          ];
        };

      sentinel = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = {inherit inputs;};
        modules = [
          nixos-hardware.nixosModules.raspberry-pi-3
          sops-nix.nixosModules.sops
          ./hosts/sentinel
        ];
      };

      hearth = let
        username = "michaelvessia";
        specialArgs = {
          inherit username inputs pkgs-unstable;
          enableHomelabSkills = false;
        };
      in
        nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          system = "x86_64-linux";
          modules = [
            disko.nixosModules.disko
            sops-nix.nixosModules.sops
            ./hosts/hearth
          ];
        };

      foundry = let
        username = "michaelvessia";
        specialArgs = {
          inherit username inputs pkgs-unstable;
          enableHomelabSkills = false;
        };
      in
        nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          system = "x86_64-linux";
          modules = [
            ./hosts/foundry
            ./modules/grok-requirements.nix
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                sops-nix.homeManagerModules.sops
                inputs.worktrunk.homeModules.default
              ];
              home-manager.extraSpecialArgs = inputs // specialArgs;
              home-manager.users.${username} = import ./users/foundry/home.nix;
            }
          ];
        };

      dev-machine = let
        username = "michaelvessia";
        specialArgs = {
          inherit username inputs pkgs-unstable;
          enableHomelabSkills = false;
        };
      in
        nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          system = "x86_64-linux";
          modules = [
            ./hosts/dev-machine
            ./modules/grok-requirements.nix
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                inputs.worktrunk.homeModules.default
              ];
              home-manager.extraSpecialArgs = inputs // specialArgs;
              home-manager.users.${username} = import ./users/dev-machine/home.nix;
            }
          ];
        };
    };

    # `deploy .#<host>` pushes a host's configuration over SSH.
    deploy = {
      # The deploying machine builds each closure and copies it to the target,
      # so targets never build. `fleet` adds --remote-build on Darwin, which
      # cannot build Linux closures.
      remoteBuild = false;
      user = "root";
      # `groups` names the machines whose SSH key the node accepts, for `fleet`.
      nodes = let
        # NixOS nodes accept root logins by SSH key only, so no sudo prompt.
        nixosNode = name: groups: {
          hostname = name;
          sshUser = "root";
          inherit groups;
          profiles.system.path =
            deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.${name};
        };
      in {
        foundry = nixosNode "foundry" ["from-flomac" "from-framework13"];
        forge = nixosNode "forge" ["from-framework13"];
        sentinel = {
          hostname = "192.168.1.37";
          sshUser = "pi";
          sshOpts = ["-F" "/dev/null"];
          groups = ["from-framework13"];
          profiles.system.path =
            deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.sentinel;
        };
        hearth = nixosNode "hearth" ["from-framework13" "from-forge"];
        framework13 = nixosNode "framework13" ["from-forge"];
        # Dev-machine has passwordless sudo and no root login.
        dev-machine = nixosNode "dev-machine" ["from-flomac"] // {sshUser = "michaelvessia";};
        flomac = {
          hostname = "flomac";
          sshUser = "michael.vessia";
          interactiveSudo = true;
          # Only Darwin can build this closure.
          remoteBuild = true;
          profiles.system.path =
            deploy-rs.lib.aarch64-darwin.activate.darwin self.darwinConfigurations.flomac;
        };
      };
    };

    darwinConfigurations = {
      flomac = let
        username = "michael.vessia";
        system = "aarch64-darwin";
        specialArgs = {
          inherit username;
          inherit inputs;
          pkgs-unstable = nixpkgs-unstable.legacyPackages.${system};
          enableHomelabSkills = false;
        };
      in
        darwin.lib.darwinSystem {
          inherit system;
          inherit specialArgs;

          modules = [
            ./hosts/flomac/default.nix
            ./modules/grok-requirements.nix

            # make home-manager as a module of nix-darwin
            # so that home-manager configuration will be deployed automatically when executing `darwin-rebuild switch`
            home-manager.darwinModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                sops-nix.homeManagerModules.sops
                inputs.worktrunk.homeModules.default
              ];

              home-manager.extraSpecialArgs = inputs // specialArgs;
              home-manager.users.${username} = import ./users/${username}/home.nix;
            }
          ];
        };
    };
  };
}
