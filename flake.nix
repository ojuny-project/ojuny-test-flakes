{
  description = "Ojuny test flakes";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      source = nixpkgs.lib.cleanSource ./.;
    in
    {
      apps = forAllSystems (system: {
        ci = {
          type = "app";
          program = "${
            nixpkgs.legacyPackages.${system}.writeShellApplication {
              name = "ci";
              runtimeInputs = [ nixpkgs.legacyPackages.${system}.nix ];
              text = ''
                exec nix flake check "$@"
              '';
            }
          }/bin/ci";
        };
      });

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          examples = pkgs.runCommand "check-test-flakes" { } ''
            for example in other-distro-home-manager nixos-home-manager nixos-module; do
              test -f ${source}/$example/flake.nix
              test -f ${source}/$example/flake.lock
            done
            test -x ${source}/scripts/check-all.sh
            touch $out
          '';

          default = self.checks.${system}.examples;

          hydra-jobs =
            assert nixpkgs.lib.assertMsg (
              builtins.attrNames self.hydraJobs == [ "x86_64-linux" ]
            ) "hydraJobs must expose only x86_64-linux";
            assert nixpkgs.lib.assertMsg (
              self.hydraJobs.x86_64-linux ? full
            ) "hydraJobs.x86_64-linux must include a full build";
            pkgs.runCommand "check-hydra-jobs" { } "touch $out";
        }
      );

      hydraJobs = {
        x86_64-linux =
          nixpkgs.lib.filterAttrs (_: nixpkgs.lib.isDerivation) (self.packages.x86_64-linux or { })
          // {
            full = self.checks.x86_64-linux.default;
            checks = self.checks.x86_64-linux;
          };
      };
    };
}
