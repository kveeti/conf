{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    disko = {
      url = "github:nix-community/disko/a4cb7bf73f264d40560ba527f9280469f1f081c6";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    money.url = "github:kveeti/money/main";
    mov.url = "github:kveeti/mov";

    tasks = {
      url = "github:kveeti/tasks/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    food.url = "github:kveeti/food/master";
    pt = {
      url = "github:kveeti/pt/dc490c0369cdd8e70ebcf527e48a45b4f4a45339";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rss.url = "github:kveeti/rss/4be481b1fea75dea3cb3901579fb0d5e48946b2d";
    weather.url = "github:kveeti/weather/6af9846820941a85aba04ea9a040308a2c23b358";

    microvm = {
      url = "github:astro/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    secrets-pc.follows = "secrets";

    llama-cpp = {
      url = "github:ggml-org/llama.cpp/v1.1.1";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    secrets.url = "git+file:///home/veeti/code/secrets";
    secrets-worker.follows = "secrets";
    secrets-atx.follows = "secrets";
    secrets-o11y.follows = "secrets";
    secrets-router.follows = "secrets";
  };

  outputs = { self, nixpkgs, nixpkgs-darwin, nixpkgs-unstable, nix-darwin, nix-homebrew, agenix, nixvim, disko, lanzaboote, money, mov, food, rss, tasks, weather, pt, microvm, home-manager, secrets, secrets-atx, secrets-worker, secrets-o11y, secrets-router, secrets-pc, llama-cpp }:
    let
      inventory = import ./inventory.nix;
      routerInventory = import ./hosts/router/inventory.nix { inherit inventory; lib = nixpkgs.lib; };
      atxInventory = import ./hosts/atx/inventory.nix { inherit inventory; lib = nixpkgs.lib; };

      mkHost = {
        hostName,
        modules,
        specialArgs ? {},
      }:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inventory; } // specialArgs;
          modules = [ { networking.hostName = hostName; } ] ++ modules;
        };
    in {
      lib = {
        inherit inventory mkHost;
      };

      nixosModules = {
        base = ./modules/profiles/base.nix;
        server = ./modules/profiles/server.nix;
      };

      nixosConfigurations = rec {
        router = mkHost {
          hostName = "router";
          specialArgs = {
            adminKeys = (import secrets-router).keys.sshAdmins;
            inventory = routerInventory;
            vlan111OutboundAllowedIP = (import secrets-router).vlan111OutboundAllowedIP;
            pkgs-unstable = import nixpkgs-unstable { system = "x86_64-linux"; };
          };
          modules = [
            disko.nixosModules.disko
            lanzaboote.nixosModules.lanzaboote
            microvm.nixosModules.host
            secrets-router.nixosModules.router
            {
              microvm.vms.homeassistant.config = {
                disabledModules = [
                  "services/home-automation/home-assistant.nix"
                ];
                imports = [
                  "${nixpkgs-unstable}/nixos/modules/services/home-automation/home-assistant.nix"
                ];
              };
            }
            ./hosts/router
          ];
        };

        router-recovery = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = {
            adminKeys = (import secrets-router).keys.sshAdmins;
            inventory = routerInventory;
            routerSystem = router.config.system.build.toplevel;
            diskoPackage = disko.packages.x86_64-linux.disko;
          };
          modules = [ ./hosts/router/recovery.nix ];
        };

        atx = mkHost {
          hostName = "atx";
          specialArgs = {
            adminKeys = (import secrets-atx).keys.sshAdmins;
            inventory = atxInventory;
            inherit rss weather;
            pkgs-unstable = import nixpkgs-unstable { system = "x86_64-linux"; };
          };
          modules = [
            disko.nixosModules.disko
            microvm.nixosModules.host
            secrets-atx.nixosModules.atx
            ./hosts/atx
          ];
        };

        worker = mkHost {
          hostName = "worker";
          specialArgs = {
            adminKeys = (import secrets-worker).keys.sshAdmins;
            shareKeys = (import secrets-worker).keys.sshShare;
            inherit food money mov pt rss tasks weather;
          };
          modules = [
            disko.nixosModules.disko
            lanzaboote.nixosModules.lanzaboote
            secrets-worker.nixosModules.worker
            ./hosts/worker
          ];
        };

        pc = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [
            disko.nixosModules.disko
            microvm.nixosModules.host
            home-manager.nixosModules.home-manager
            ./hosts/pc/configuration.nix
            ./hosts/pc/disk.nix
            ./hosts/pc/hardware-config.nix
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "bak";
              home-manager.extraSpecialArgs = {
                inherit nixpkgs;
                pkgs-unstable = import nixpkgs-unstable { system = "x86_64-linux"; };
              };
              home-manager.sharedModules = [ nixvim.homeModules.nixvim ];
              home-manager.users.veeti = import ./hosts/pc/home.nix;
            }
            secrets-pc.nixosModules.pc
          ];
          specialArgs = {
            inherit inventory;
            inputs = { inherit lanzaboote llama-cpp; };
            pkgs-unstable = import nixpkgs-unstable { system = "x86_64-linux"; };
            keys = (import secrets-pc).keys;
          };
        };

        o11y = mkHost {
          hostName = "o11y";
          specialArgs = {
            adminKeys = (import secrets-o11y).keys.sshAdmins;
          };
          modules = [
            disko.nixosModules.disko
            lanzaboote.nixosModules.lanzaboote
            secrets-o11y.nixosModules.o11y
            ./hosts/o11y
          ];
        };
      };

      darwinConfigurations.e = nix-darwin.lib.darwinSystem {
        specialArgs = {
          inherit self nixpkgs-unstable agenix nixvim;
          nixpkgs = nixpkgs-darwin;
        };
        modules = [
          home-manager.darwinModules.home-manager
          nix-homebrew.darwinModules.nix-homebrew
          secrets.darwinModules.mac
          ./hosts/mac
        ];
      };
    };
}
