#!/bin/bash
# Rehearse a new machine, by hand: get the SSH key back with only the public repo
# and the real passphrases (type them from paper). test/tests/90-keys.bats does the
# same with throwaway keys. Works in an empty home folder in RAM, removed at the
# end. Runs only the repo's decrypt script (not the package or system ones) and
# only puts .ssh in place. Changes nothing in the real home folder.
set -euo pipefail
repo=${1:-SjorsLockhorst}
real=$HOME
new=$(mktemp -d -p "$XDG_RUNTIME_DIR" newhome.XXXX)
trap 'rm -rf "$new"' EXIT
# A clean environment: no agent, no keyring, no config from this machine
as_new() { env -i HOME="$new" PATH=/usr/bin TERM="$TERM" LANG="${LANG:-C.UTF-8}" "$@"; }
step() { printf '\n\e[1m== %s\e[0m\n' "$*"; }

step "1/4 Download the dotfiles into an empty home ($repo)"
as_new chezmoi init --promptString email=rehearsal@example.com \
    --promptBool zsh=true,nvim=true,plasma_i3=false,hyprland=true,gui_packages=false,latex=false,obsidian=false,backup=true \
    "$repo"
src=$new/.local/share/chezmoi
echo "commit: $(git -C "$src" log -1 --format='%h %s')"
[[ ! -e $new/.config/chezmoi/key-pq.txt && ! -e $new/.ssh ]] && echo "no keys here yet"

step "2/4 The decrypt script asks for the age passphrases"
find "$src/.chezmoiscripts" -type f ! -name '*decrypt-private-key*' -delete
as_new chezmoi apply --include scripts

step "3/4 chezmoi decrypts the SSH keys"
as_new chezmoi apply "$new/.ssh"
for k in id_ed25519 id_rsa; do
    [[ -f $new/.ssh/$k ]] || continue
    cmp -s "$new/.ssh/$k" "$real/.ssh/$k" && echo "$k: same as on this machine" \
        || { echo "$k: DIFFERENT from this machine's"; exit 1; }
done

step "4/4 Log in to GitHub with the decrypted key (asks the SSH passphrase)"
out=$(as_new ssh -F none -i "$new/.ssh/id_ed25519" -o IdentitiesOnly=yes -o IdentityAgent=none \
    -T git@github.com 2>&1) || true
echo "$out" | tail -1
grep -q 'successfully authenticated' <<<"$out" || { echo "LOGIN FAILED"; exit 1; }
step "REHEARSAL PASSED"
