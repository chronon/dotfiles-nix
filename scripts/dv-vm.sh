#!/bin/sh
# dev-nix side of dvpull/dvsync. Runs as chronon, so the Mac trusts nothing it prints.
set -eu

repo=${DV_REPO:-$HOME/dotfiles}

if [ "${1:-}" = init ]; then
  if [ -L "$repo" ]; then rm "$repo"; fi
  if [ ! -d "$repo/.git" ]; then git init -q -b main "$repo"; fi
  exit 0
fi

cd "$repo"

snaptree() {
  gd=$(git rev-parse --absolute-git-dir)
  rm -f "$gd/dv-index"
  if [ -f "$gd/index" ]; then cp "$gd/index" "$gd/dv-index"; fi
  GIT_INDEX_FILE=$gd/dv-index git add -A
  GIT_INDEX_FILE=$gd/dv-index git write-tree
  rm -f "$gd/dv-index"
}

case ${1:-} in
snapshot)
  t=$(snaptree)
  if p=$(git rev-parse -q --verify HEAD); then set -- -p "$p"; else set --; fi
  c=$(git -c user.name=dv -c user.email=dv@dev-nix commit-tree --no-gpg-sign "$@" -m dv-snapshot "$t")
  git update-ref refs/dv/snapshot "$c"
  echo "$c"
  ;;
sync)
  if [ "$2" != force ]; then
    t=$(snaptree)
    if [ "$t" != "$2" ]; then exit 3; fi
  fi
  git symbolic-ref HEAD refs/heads/main
  git reset -q --hard refs/dv/mac
  git clean -fdq
  git reset -q refs/dv/head
  git add -N .
  ;;
*)
  echo "usage: dv-vm.sh init|snapshot|sync TREE|force" >&2
  exit 2
  ;;
esac
