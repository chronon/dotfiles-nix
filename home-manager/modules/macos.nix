{
  config,
  pkgs,
  lib,
  dotfiles,
  ...
}:

let
  orbTools = [
    "claude"
    "codex"
    "pi"
  ];
in
{

  home = {
    packages = with pkgs; [
      _1password-cli
      cloudflared
      hcloud
      unixtools.watch
      (writeShellScriptBin "tailscale" ''
        exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"
      '')
      (writeShellScriptBin "rex" ''
        exec "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex" "$@"
      '')
    ];

    file = {
      ".1password/agent.sock" = {
        source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
      };
      "bin/smerge" = {
        source = config.lib.file.mkOutOfStoreSymlink "/Applications/Sublime Merge.app/Contents/SharedSupport/bin/smerge";
      };
    };
  };

  programs.ssh.includes = [ "~/.orbstack/ssh/config" ];

  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;
    initContent = lib.mkBefore ''
      if [[ -z ''${INSIDE_FISH-} ]] && command -v fish >/dev/null; then
        export INSIDE_FISH=1
        exec fish -l
      fi
    '';
  };

  programs.fish.functions =
    lib.genAttrs orbTools (tool: {
      body = "__orb_tool ${tool} $argv";
    })
    // {
      codex.body = "__orb_tool codex --no-daemon $argv";

      __orb_dir.body = ''
        set -l vmdir "/mnt/mac"(pwd -P)
        set -l fstype (orb findmnt -no FSTYPE -T $vmdir 2>/dev/null)
        if test "$fstype" = virtiofs
            echo $vmdir
        else
            echo "orb: $PWD is not mounted in the VM" >&2
            return 1
        end
      '';

      __orb_run.body = ''
        orb bash -c 'export PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH" DIRENV_LOG_FORMAT=; cd "$0" || exit 1; if command -v direnv >/dev/null; then exec direnv exec . "$@"; else exec "$@"; fi' $argv
      '';

      __orb_tool.body = ''
        set -l tool $argv[1]
        set -l vmdir (__orb_dir 2>/dev/null)
        if test -z "$vmdir"
            set vmdir "/home/${config.home.username}"
            echo "orb: $PWD is not mounted in the VM, running $tool in $vmdir" >&2
        end
        __orb_run $vmdir $tool $argv[2..]
      '';

      dvs.body = ''
        set -l vmdir (__orb_dir); or return 1
        if test (count $argv) -gt 0
            __orb_run $vmdir $argv
        else
            __orb_run $vmdir fish
        end
      '';

      dvup.body = ''
        set -l vmdir (__orb_dir); or return 1
        __orb_run $vmdir docker compose -f ../../utility/compose.yml up -d; or return 1
        __orb_run $vmdir docker compose up -d $argv
      '';

      dvdown.body = ''
        set -l vmdir (__orb_dir); or return 1
        __orb_run $vmdir docker compose down $argv; or return 1
        __orb_run $vmdir docker compose -f ../../utility/compose.yml down
      '';

      dvsys.body = ''
        set -l m dev-nix
        set -l lines (orb -m $m nix --extra-experimental-features 'nix-command flakes' \
            build --no-link --print-out-paths "/mnt/mac${dotfiles}#nixosConfigurations.$m.config.system.build.toplevel")
        or begin
            printf '%s\n' $lines >&2
            return 1
        end
        set -l out (string match -rg '(/nix/store/[0-9a-z]{32}-[A-Za-z0-9+._?=-]+)' -- $lines)[-1]
        test -n "$out"; or begin
            printf '%s\n' $lines >&2
            return 1
        end
        orb -m $m -u root sh -c 'nix-env -p /nix/var/nix/profiles/system --set "$0" && exec "$0/bin/switch-to-configuration" switch' $out
      '';

      hcloud.body = ''
        HCLOUD_TOKEN='op://4pswfrz4cyx6mbnbbh5i2m3h4y/p2yinppvfcmgt7v5yxb77mfvpy/rh45gezz6lztqp2ltlpwyun2f4' op run --no-masking -- hcloud $argv
      '';
    };
}
