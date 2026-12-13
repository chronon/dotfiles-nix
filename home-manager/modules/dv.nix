{ dotfiles, ... }:

let
  machine = "dev-nix";
  remote = "${machine}@orb:dotfiles";
  sshOpts = "-o ForwardAgent=no -o ClearAllForwardings=yes -o BatchMode=yes";
  vmScript = ../../scripts/dv-vm.sh;
in
{
  programs.fish.functions = {
    __dv_git.body = ''
      env GIT_SSH_COMMAND='ssh ${sshOpts}' git -C ${dotfiles} $argv
    '';

    __dv_ssh.body = ''
      command ssh ${sshOpts} ${machine}@orb $argv
    '';

    __dv_vm.body = ''
      __dv_ssh sh -s -- $argv <${vmScript}
    '';

    __dv_tree.body = ''
      set -l gd (__dv_git rev-parse --absolute-git-dir); or return 1
      set -l idx $gd/dv-index
      rm -f $idx
      test -f $gd/index; and cp $gd/index $idx
      if test "$argv[1]" = -u
          env GIT_INDEX_FILE=$idx git -C ${dotfiles} add -u
      else
          env GIT_INDEX_FILE=$idx git -C ${dotfiles} add -A
      end
      and set -l t (env GIT_INDEX_FILE=$idx git -C ${dotfiles} write-tree)
      rm -f $idx
      test -n "$t"; or return 1
      if __dv_git ls-tree -r --name-only $t | string match -qir '^(secrets|\.claude)/'
          echo "dv: secrets/ or .claude/ is in the tree, refusing" >&2
          return 1
      end
      echo $t
    '';

    dvpull.body = ''
      set -l snap (__dv_vm snapshot | string match -r '^[0-9a-f]{40}$')[-1]
      test -n "$snap"; or begin
          echo "dv: snapshot failed" >&2
          return 1
      end
      __dv_git fetch -q --no-tags --no-write-fetch-head ${remote} +refs/dv/snapshot:refs/dv/vm
      and test (__dv_git rev-parse refs/dv/vm) = $snap
      or begin
          echo "dv: fetch failed" >&2
          return 1
      end
      set -l base (__dv_git rev-parse -q --verify 'refs/dv/base^{tree}'); or begin
          echo "dv: run dvsync --init first" >&2
          return 1
      end
      set -l vm (__dv_git rev-parse 'refs/dv/vm^{tree}')
      if test $vm = $base
          echo "dv: no agent changes"
          dvsync
          return
      end

      set -l paths (__dv_git diff --no-renames --name-only -z $base $vm | string split0)
      set -l bad (string match -eir '^(secrets|\.git|\.claude)(/|$)' -- $paths)
      set -a bad (printf '%s\0' $paths | __dv_git check-ignore --no-index -z --stdin | string split0)
      set -a bad (__dv_git diff --raw --no-renames $base $vm | string match -r '^:\d+ 160000 .*')
      if set -q bad[1]
          echo "dv: refusing, the agent changed protected or ignored paths:" >&2
          printf '  %s\n' $bad >&2
          return 1
      end

      __dv_git diff --stat $base $vm
      set -l bin (__dv_git diff --numstat --no-renames $base $vm | string match -rg '^-\t-\t(.*)$')
      if set -q bin[1]
          echo "dv: warning: binary changes, contents not shown below:"
          printf '  %s\n' $bin
      end
      if __dv_git diff --no-color --no-ext-diff -a $base $vm | LC_ALL=C grep '^+' | LC_ALL=C grep -q (printf '[\001-\010\013\014\016-\037\177]')
          echo "dv: warning: added lines contain control characters, which can hide text in the pager"
      end
      __dv_git diff --no-ext-diff $base $vm
      read -l -P 'Apply to the Mac checkout? [y/N] ' ok
      test "$ok" = y; or return 1

      __dv_git diff --binary --no-ext-diff $base $vm | __dv_git apply -N --allow-empty
      or begin
          echo "dv: doesn't apply over your uncommitted edits; resolve and rerun" >&2
          return 1
      end
      __dv_git update-ref refs/dv/base $vm
      dvsync
    '';

    dvsync.body = ''
      set -l mode $argv[1]
      set -l t (__dv_tree); or return 1
      set -l expect (__dv_git rev-parse -q --verify 'refs/dv/base^{tree}')
      switch "$mode"
          case --init
              __dv_vm init; or return 1
              set expect force
          case --force
              set expect force
          case ""
              test -n "$expect"; or begin
                  echo "dv: run dvsync --init first" >&2
                  return 1
              end
              if test "$t" = "$expect"
                  and test (__dv_git rev-parse HEAD) = (__dv_git rev-parse -q --verify refs/dv/synced-head)
                  return 0
              end
          case '*'
              echo "usage: dvsync [--init|--force]" >&2
              return 1
      end

      set -l c (__dv_git commit-tree --no-gpg-sign -p HEAD -m dv-mac $t); or return 1
      __dv_git push -q -f ${remote} $c:refs/dv/mac HEAD:refs/dv/head; or begin
          echo "dv: push to the VM failed" >&2
          return 1
      end
      __dv_vm sync $expect
      switch $status
          case 0
          case 3
              echo "dv: the VM has changes you haven't pulled; run dvpull, or dvsync --force to discard them" >&2
              return 1
          case '*'
              echo "dv: sync in the VM failed" >&2
              return 1
      end
      __dv_git update-ref refs/dv/base $t
      __dv_git update-ref refs/dv/synced-head HEAD
      if test "$mode" = --init
          __dv_ssh "sh -c 'umask 077 && mkdir -p dotfiles/secrets && cat >dotfiles/secrets/git_identity.conf'" <${dotfiles}/secrets/git_identity.conf
      end
    '';

    dvsys.body = ''
      set -l t (__dv_tree -u); or return 1
      __dv_git archive --format=tar $t | orb -m ${machine} -u root /run/current-system/sw/bin/sh -c '
          set -eu
          umask 077
          export PATH=/run/current-system/sw/bin
          d=/var/lib/dvsys
          install -d -m 700 "$d"
          rm -rf "$d/src.new"
          mkdir "$d/src.new"
          tar -x --no-same-owner -C "$d/src.new"
          rm -rf "$d/src"
          mv "$d/src.new" "$d/src"
          nix build --extra-experimental-features "nix-command flakes" --out-link "$d/result" "path:$d/src#nixosConfigurations.${machine}.config.system.build.toplevel"
          out=$(readlink -f "$d/result")
          nix-env -p /nix/var/nix/profiles/system --set "$out"
          exec "$out/bin/switch-to-configuration" switch'
    '';
  };
}
