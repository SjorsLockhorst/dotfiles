#!/usr/bin/env bats
# Getting the encrypted SSH key back on a new machine, with the repo's own config
# template and decrypt script. run.sh hands the VM the real age keys, so that
# apply never asks a passphrase: here a throwaway repo with throwaway keys does.
# With the real passphrases: test/recovery.sh, by hand.
load helpers

# chezmoi's prompt needs a real terminal: a private tmux server types into it.
term() { env -u TMUX tmux -S "$BATS_FILE_TMPDIR/tmux" -f /dev/null "$@" 3>&-; }

# start <name> <command>: in its own terminal; its exit code goes to <name>.exit
start() {
    term new-window -d -t t: -n "$1" "$2; echo \$? >'$BATS_FILE_TMPDIR/$1.exit'; sleep 60"
}

# answer <name> <text> <passphrase>: type it once a prompt shows on or below <text>
answer() {
    for _ in $(seq 150); do
        term capture-pane -p -t "t:$1" | grep -A1 -F "$2" | grep -qi 'passphrase.*:' && break
        sleep 0.1
    done
    sleep 1
    term send-keys -t "t:$1" -l "$3"
    sleep 0.3
    term send-keys -t "t:$1" Enter
}

# finish <name>: print its screen, return its exit code
finish() {
    for _ in $(seq 150); do [ -f "$BATS_FILE_TMPDIR/$1.exit" ] && break; sleep 0.1; done
    term capture-pane -p -t "t:$1" | grep -v '^\s*$' || true
    return "$(cat "$BATS_FILE_TMPDIR/$1.exit" 2>/dev/null || echo 124)"
}

setup_file() {
    cd "$BATS_FILE_TMPDIR"
    local src
    src=$(chezmoi source-path)
    mkdir -p keys repo/.chezmoiscripts repo/private_dot_ssh
    age-keygen -pq -o keys/key-pq.txt
    age-keygen -pq=false -o keys/key.txt
    ssh-keygen -q -t ed25519 -N 'ssh pass' -f keys/id_ed25519
    cp "$src/.chezmoiignore" repo/
    cp "$src"/.chezmoiscripts/*decrypt-private-key* repo/.chezmoiscripts/
    sed -E "s|^( *recipient = ).*|\1\"$(age-keygen -y keys/key-pq.txt)\"|" \
        "$src/.chezmoi.toml.tmpl" >repo/.chezmoi.toml.tmpl
    age -a -r "$(age-keygen -y keys/key-pq.txt)" \
        -o repo/private_dot_ssh/encrypted_private_id_ed25519.age keys/id_ed25519

    term new-session -d -s t -x 130 -y 40 'sleep 600'
    for key in key-pq key; do
        start "mk-$key" "age -p -a -o repo/$key.txt.age keys/$key.txt"
        answer "mk-$key" 'Enter passphrase' "$key pass"
        answer "mk-$key" 'Confirm passphrase' "$key pass"
        finish "mk-$key"
    done
}

teardown_file() {
    term kill-server || true
}

# new_home <name>: an empty home folder with the throwaway repo in it
new_home() {
    home=$BATS_FILE_TMPDIR/$1
    mkdir -p "$home/.local/share"
    cp -a "$BATS_FILE_TMPDIR/repo" "$home/.local/share/chezmoi"
    # Nothing from this machine: no config, no agent
    clean="env -i HOME='$home' PATH=/usr/bin TERM=screen"
}

init_args='--promptString email=a@b --promptBool zsh=true,nvim=true,plasma_i3=false,hyprland=true,gui_packages=false,latex=false,obsidian=false,backup=true'

@test "a new machine gets the SSH key back with only the passphrases" {
    new_home new
    start new "$clean chezmoi init --apply $init_args"
    answer new 'Decrypting key-pq.txt.age' 'key-pq pass'
    answer new 'Decrypting key.txt.age' 'key pass'
    finish new
    cmp "$home/.ssh/id_ed25519" "$BATS_FILE_TMPDIR/keys/id_ed25519"
    for f in .ssh/id_ed25519 .config/chezmoi/key-pq.txt .config/chezmoi/key.txt; do
        [ "$(stat -c %a "$home/$f")" = 600 ]
    done
    # The encrypted keys stay in the repo
    [ -z "$(find "$home" -maxdepth 1 -name 'key*')" ]
}

@test "a machine with only the old key is asked just the new passphrase" {
    new_home old
    install -D -m 600 "$BATS_FILE_TMPDIR/keys/key.txt" "$home/.config/chezmoi/key.txt"
    printf '%s\n' 'encryption = "age"' '[age]' 'identity = "~/.config/chezmoi/key.txt"' '[data]' \
        'email = "kept@example.com"' 'zsh = true' 'nvim = true' 'plasma_i3 = false' 'hyprland = true' \
        'gui_packages = false' 'latex = false' 'obsidian = false' 'backup = true' \
        >"$home/.config/chezmoi/chezmoi.toml"
    start old "$clean sh -c 'chezmoi init && chezmoi apply'"
    answer old 'Decrypting key-pq.txt.age' 'key-pq pass'
    run finish old
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output != *'Decrypting key.txt.age'* ]]
    cmp "$home/.ssh/id_ed25519" "$BATS_FILE_TMPDIR/keys/id_ed25519"
    # Its earlier answers are kept
    grep -q 'kept@example.com' "$home/.config/chezmoi/chezmoi.toml"
}

@test "a wrong passphrase stops the apply and leaves no key behind" {
    new_home wrong
    start wrong "$clean chezmoi init --apply $init_args"
    answer wrong 'Decrypting key-pq.txt.age' 'not the passphrase'
    run finish wrong
    echo "$output"
    [ "$status" -ne 0 ]
    [[ $output == *'incorrect passphrase'* ]]
    [ ! -e "$home/.config/chezmoi/key-pq.txt" ]
    [ ! -e "$home/.ssh/id_ed25519" ]
}

@test "encrypted files in the repo are only for the post-quantum key" {
    src=$(chezmoi source-path)
    checked=0
    while read -r f; do
        # Encrypted to the old key; until it's revoked
        [[ $f == */encrypted_private_id_rsa.age ]] && continue
        kinds=$(sed '/^-----/d' "$f" | base64 -d | head -c 8192 | grep -aoE '^-> [A-Za-z0-9]+' | sort -u)
        echo "$f: $kinds"
        [ "$kinds" = '-> mlkem768x25519' ]
        checked=$((checked + 1))
    done < <(find "$src" -name 'encrypted_*' -not -path '*/.git/*')
    [ "$checked" -gt 0 ]
}

@test "no plain private key in the repo" {
    run grep -rlE '^(AGE-SECRET-KEY-|-----BEGIN [A-Z ]*PRIVATE KEY)' "$(chezmoi source-path)" \
        --exclude-dir=.git --exclude-dir=out
    echo "$output"
    [ "$status" -eq 1 ]
}

@test "the SSH agent signs with a passphrase saved in the keyring" {
    skip_unless hyprland
    # Its own D-Bus session, keyring and agent, away from the user's
    T=$BATS_TEST_TMPDIR
    mkdir -p "$T/home/.ssh" "$T/run/gcr"
    chmod 700 "$T/run" "$T/home/.ssh"
    cp "$BATS_FILE_TMPDIR"/keys/id_ed25519* "$T/home/.ssh/"
    echo data >"$T/data"
    cat >"$T/session" <<'SH'
printf dummy | gnome-keyring-daemon --unlock --components=secrets
gdbus wait --session --timeout 10 org.freedesktop.secrets
# The schema too: the agent searches by it
printf 'ssh pass' | secret-tool store --label=test unique "ssh-store:$HOME/.ssh/id_ed25519" \
    xdg:schema org.freedesktop.Secret.Generic
/usr/lib/gcr-ssh-agent --base-dir "$XDG_RUNTIME_DIR/gcr" &
agent=$!
for _ in $(seq 50); do [ -S "$SSH_AUTH_SOCK" ] && break; sleep 0.1; done
# setsid: no terminal to ask the passphrase in
timeout 10 setsid -w ssh-keygen -Y sign -n test -f "$HOME/.ssh/id_ed25519.pub" "$1" </dev/null
kill $agent
SH
    env -u DISPLAY -u WAYLAND_DISPLAY -u SSH_ASKPASS HOME="$T/home" XDG_DATA_HOME="$T/data-home" \
        XDG_RUNTIME_DIR="$T/run" SSH_AUTH_SOCK="$T/run/gcr/ssh" \
        timeout 30 dbus-run-session -- bash "$T/session" "$T/data" 3>&-
    pkill -f "$T/run/gcr" || true
    [ -s "$T/data.sig" ]
}
