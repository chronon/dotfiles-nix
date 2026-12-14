# dotfiles

Personal configuration management using Nix and Home Manager across macOS and Linux hosts.

## Quick start

```bash
git clone https://github.com/chronon/dotfiles-nix.git ~/dotfiles
cd ~/dotfiles
./scripts/bootstrap.sh   # enable Nix flakes, prepare secrets/
./build.sh               # inject secrets from 1Password, apply config for this host
```

To apply without secret injection: `home-manager switch --flake .#$USER@$(hostname -s)`

## Dev VM (dev-nix)

dev-nix is an isolated OrbStack NixOS machine for agent work. Its system config is `nixos/dev/`,
applied from the Mac with `dvsys`; home-manager runs inside it. It doesn't mount this repo:
`~/dotfiles` there is a clone that agents edit.

### Create it

On the Mac, from `~/dotfiles`:

```fish
orb create --isolated --isolate-network \
  --mount /Volumes/dev/machines:/mnt/mac/Volumes/dev/machines \
  --mount /Volumes/dev/<project>:/mnt/mac/Volumes/dev/<project> \
  nixos:unstable dev-nix
orb default dev-nix
dvsys                 # build and activate the system as root; the VM has no sudo afterwards
dvsync --init         # seed ~/dotfiles in the VM and copy the git identity
dvs ./build.sh        # first home-manager build, inside the VM
orb restart dev-nix   # restart user services (Rex, rootless Docker) under the new config
```

Add a `--mount` for each project tree agents work in, at the Mac path under `/mnt/mac`, which the
orb shims rely on. Create it isolated from the start: turning isolation on later reportedly leaves `/mnt/mac`
traversable. Before `dvsys`, check that `orb -m dev-nix cat /etc/nixos/orbstack.nix` matches
`nixos/dev/orbstack.nix` and that `stateVersion` in `/etc/nixos/configuration.nix` matches
`nixos/dev/default.nix`. After the restart, `rex server status` in the VM should show Tailscale
running with `tag:rex`. Log in to Claude Code and Codex in the VM.

### Edit loop

```fish
dvpull          # review the clone's edits and apply them here, uncommitted; then ./build.sh
dvsync          # after committing here: reset the clone to this checkout
dvsync --force  # throw away edits in the clone that you haven't pulled
```

`dvpull` runs `dvsync` itself. Run `dvsys` when `nixos/dev/` changes, and `dvs ./build.sh` when
the VM's home config changes.

### GitHub auth (dev VMs)

There's no 1Password CLI on dev VMs, and `gh`'s config dir is a read-only Nix symlink, so
`gh auth login` can't write to it. Use a fine-grained PAT in a fish universal variable instead:

```fish
set -Ux GH_TOKEN github_pat_xxxxx
```

`GH_TOKEN` is stored cleartext in `~/.config/fish/fish_variables` — fine for a throwaway VM. For a
per-session token that isn't persisted, use `export GH_TOKEN=...`.

## Hosts

- **kanzi** — ARM64 macOS
- **kaxair** — x86_64 NixOS (MacBook Air); system config in `nixos/kaxair/`
- **dev-\*** — headless aarch64-linux NixOS VMs on OrbStack (shared config)

## Reference

- [AGENTS.md](AGENTS.md) — architecture and conventions
- [HOSTS.md](HOSTS.md) — setting up a new macOS or Linux machine

Requires Nix with flakes enabled, the 1Password CLI for secrets, and git with SSH configured.
