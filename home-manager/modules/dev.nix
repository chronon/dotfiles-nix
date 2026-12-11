{
  config,
  pkgs,
  dotfiles,
  hostname,
  rex,
  ...
}:

{

  imports = [
    ./skills.nix
    rex.homeManagerModules.default
  ];

  home.packages = with pkgs; [
    gcc
    python3
    unzip
    claude-code
    pi-coding-agent
    codex
    hcloud
    dig
    (playwright-mcp.override {
      playwright-driver = playwright-driver // {
        browsers = playwright-driver.selectBrowsers {
          withFirefox = false;
          withWebkit = false;
        };
      };
    })
  ];

  services.rex = {
    enable = true;
    tailscale = {
      enable = true;
      hostname = "rex-${hostname}";
      advertiseTags = [ "tag:rex" ];
      allowTailnetMembers = true;
    };
  };

  home.sessionVariables.REX_AUTOSTART = "0";
  systemd.user.services.rex.Service.ExecStartPre =
    "-${pkgs.coreutils}/bin/env REX_AUTOSTART=0 ${config.services.rex.package}/bin/rex server stop";

  services.home-manager.autoExpire.enable = true;

  programs.direnv = {
    enable = true;
    silent = true;
  };

  home.file.".terminfo/g/ghostty".source = "${pkgs.ghostty.terminfo}/share/terminfo/g/ghostty";
  home.file.".terminfo/x/xterm-ghostty".source =
    "${pkgs.ghostty.terminfo}/share/terminfo/x/xterm-ghostty";

  home.file.".claude/settings.json".source =
    config.lib.file.mkOutOfStoreSymlink "${dotfiles}/claude/settings.dev.json";
  home.file.".claude/keybindings.json".source =
    config.lib.file.mkOutOfStoreSymlink "${dotfiles}/claude/keybindings.json";
  home.file.".codex/hooks.json".source =
    config.lib.file.mkOutOfStoreSymlink "${dotfiles}/codex/hooks.dev.json";

  programs.bash.enable = true;

  programs.fish.interactiveShellInit = ''
    set -gx DOCKER_HOST "unix:///run/user/"(id -u)"/docker.sock"
    set -g pure_color_hostname brred
    set -g pure_color_current_directory bryellow
  '';

  programs.fish.functions.codex.body = ''
    command codex --no-daemon $argv
  '';

  programs.fish.functions.manager.body = ''
    switch "$argv[1]"
        case "" claude
            claude --permission-mode bypassPermissions --effort high "/manager"
        case codex
            codex -c model_reasoning_effort='"xhigh"' '$manager'
        case '*'
            echo "usage: manager [claude|codex]" >&2
            return 1
    end
  '';

}
