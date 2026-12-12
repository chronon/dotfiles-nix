{ pkgs, ... }:

let
  version = "1.11.0";
  # sha256 values are copied from the release's checksums.txt
  platforms = {
    aarch64-darwin = {
      name = "darwin_arm64";
      sha256 = "4a3e4b8ec28d4f7e982bcf615012836699e94662f72e5a10c6a0a634ce254c32";
    };
    aarch64-linux = {
      name = "linux_arm64";
      sha256 = "120fa4d5878d4f2a8aec47eaf2be264abf9d4b1dbc786e6c8af6b9e355440719";
    };
    x86_64-linux = {
      name = "linux_amd64";
      sha256 = "c64ed02675de97afa265adadef349f15bcedbd1e52a30a8be70e50d9c649a517";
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
