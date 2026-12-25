{ pkgs, ... }:

let
  version = "1.12.0";
  # sha256 values are copied from the release's checksums.txt
  platforms = {
    aarch64-darwin = {
      name = "darwin_arm64";
      sha256 = "aadf1abab4ea1490879c0b9c75383dbd39eba4d6a7dd47f7286b376ef57e56e8";
    };
    aarch64-linux = {
      name = "linux_arm64";
      sha256 = "0224e988575f5085d307512c0ef4ec5e051c2c2c9191e299e5e6ec36315f6c2e";
    };
    x86_64-linux = {
      name = "linux_amd64";
      sha256 = "3caf8efa734834edab02f9f2c10318c02d0d4539e5c93630cc426a4038a03840";
    };
  };
  platform = platforms.${pkgs.stdenv.hostPlatform.system};

  coolify-cli = pkgs.stdenvNoCC.mkDerivation {
    pname = "coolify-cli";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/coollabsio/coolify-cli/releases/download/v${version}/coolify-cli_${version}_${platform.name}.tar.gz";
      inherit (platform) sha256;
    };
    sourceRoot = ".";
    installPhase = "install -Dm755 coolify $out/bin/coolify";
  };
in
{
  home.packages = [ coolify-cli ];
}
