{ pkgs, modulesPath, ... }:

{
  imports = [
    "${modulesPath}/virtualisation/lxc-container.nix"
    ./orbstack.nix
  ];

  nixpkgs.hostPlatform = "aarch64-linux";

  users.mutableUsers = false;
  users.users.chronon = {
    uid = 501;
    isSystemUser = true;
    group = "users";
    extraGroups = [ "orbstack" ];
    createHome = true;
    home = "/home/chronon";
    homeMode = "700";
    shell = pkgs.fish;
    linger = true;
    subUidRanges = [
      {
        startUid = 100000;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 100000;
        count = 65536;
      }
    ];
  };
  users.users.root.hashedPassword = "!";
  users.allowNoPasswordLogin = true;
  security.sudo.enable = false;
  programs.fish.enable = true;

  networking = {
    dhcpcd.enable = false;
    useDHCP = false;
    useHostResolvConf = false;
  };
  systemd.network = {
    enable = true;
    networks."50-eth0" = {
      matchConfig.Name = "eth0";
      networkConfig = {
        DHCP = "ipv4";
        IPv6AcceptRA = true;
      };
      linkConfig.RequiredForOnline = "routable";
    };
  };

  systemd.suppressedSystemUnits = [ "sys-kernel-debug.mount" ];

  systemd.tmpfiles.rules = [
    "L+ /bin/bash - - - - ${pkgs.bashInteractive}/bin/bash"
    "L /home/chronon/dotfiles - - - - /mnt/mac/Users/chronon/dotfiles"
    "d /etc/codex 0755 root root -"
    "L+ /etc/codex/config.toml - - - - /home/chronon/dotfiles/codex/config.dev.toml"
  ];

  time.timeZone = "America/New_York";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.optimise.automatic = true;

  virtualisation.docker.rootless = {
    enable = true;
    setSocketVariable = true;
  };

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      glib
      nss
      nspr
      at-spi2-core
      alsa-lib
      dbus
      expat
      libgbm
      libx11
      libxcb
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxkbcommon
      libxrandr
    ];
  };

  environment.systemPackages = [ pkgs.git ];

  system.stateVersion = "27.05";
}
