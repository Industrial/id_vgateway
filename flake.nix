{
  description = "id_vgateway: the host-side LLM gateway for agent microVMs: bearer swap, streaming, redaction, session budget, audit log";

  # Consumers set `inputs.nixpkgs.follows`, so this pin only matters for
  # building the repository on its own. The flake takes nothing from devenv:
  # devenv.nix is the development environment, this file is what consumers get.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # The coverage gate's tool, for devenv.nix's `coverage` script, which reads
  # this input's pin from flake.lock. It is here, tag-pinned, so equilibrium
  # moves it like any other id_v* pin; the outputs below never use it.
  inputs.id_vcov = {
    url = "github:Industrial/id_vcov/v0.1.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    ...
  }: let
    # systemd units and microvm.nix guests: Linux only.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAllSystems (pkgs: rec {
      id_vgateway = pkgs.callPackage ./nix/package.nix {};
      default = id_vgateway;
    });

    overlays.default = final: _prev: {
      id_vgateway = final.callPackage ./nix/package.nix {};
    };

    # No nixosModules: the consumer declares one unit per slot (see README.md),
    # e.g. nixos-dotfiles' features/ai/agent-vm.

    checks = forAllSystems (pkgs: {
      # The package builds with its tests on (nix/package.nix: doCheck).
      package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
    });

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
