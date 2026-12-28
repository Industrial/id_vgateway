# The vgateway binary, built from Cargo.lock alone: no generated Cargo.nix,
# so a dependency bump (equilibrium's, or anyone's) needs no regeneration step.
{
  lib,
  cacert,
  rustPlatform,
}: let
  manifest = (lib.importTOML ../Cargo.toml).package;
in
  rustPlatform.buildRustPackage {
    pname = manifest.name;
    inherit (manifest) version;
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [../Cargo.toml ../Cargo.lock ../build.rs ../src ../tests];
    };
    cargoLock.lockFile = ../Cargo.lock;
    # reqwest's rustls reaches aws-lc-sys, which builds its vendored C sources;
    # nixpkgs' cargoUseSystemLibs hook would have it link a system library that
    # is not in the build inputs.
    dontCargoUseSystemLibs = true;
    # The tests are the Voltaic `test` blocks: the pure parts, and the gateway
    # end to end against a mock upstream on loopback, and tests/vlt/binary.vlt
    # runs the binary: --help, a usage error, and `serve` on an ephemeral
    # loopback port until its own SIGTERM. Nothing leaves the build sandbox.
    doCheck = true;
    # The client loads the system's CA roots when it is built, even for the
    # loopback mock; the sandbox has none.
    preCheck = ''
      export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
    '';
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "vgateway";
    };
  }
