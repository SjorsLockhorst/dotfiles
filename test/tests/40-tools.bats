#!/usr/bin/env bats

@test "tmux loads its config" {
    tmux -L bats -f ~/.tmux.conf new-session -d
    tmux -L bats kill-server
}

@test "tpm is installed" {
    [ -x ~/.tmux/plugins/tpm/tpm ]
}

@test "vim starts without errors" {
    # -es hides errors: dump :messages to see them
    run vim -es -N -u ~/.vimrc +"redir! > $BATS_TEST_TMPDIR/msgs" +'silent messages' +'redir END' +qa
    cat "$BATS_TEST_TMPDIR/msgs"
    [ "$status" -eq 0 ]
}

@test "vim-plug is installed" {
    [ -f ~/.vim/autoload/plug.vim ]
}

@test "git config is valid" {
    git config --global --list >/dev/null
}

@test "own scripts in ~/.local/bin are executable" {
    for f in theme-set theme-list theme-render theme-menu tmux-sessionizer pkg; do
        [ -x ~/.local/bin/$f ]
    done
}

# pkg_pick <mode> <fzf query>: run pkg with the only match picked, and sudo and
# yay replaced by stubs that print what they'd run.
pkg_pick() {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/sh\necho "sudo $*"\n' >"$BATS_TEST_TMPDIR/bin/sudo"
    cat >"$BATS_TEST_TMPDIR/bin/yay" <<'EOF'
#!/bin/sh
[ "$1" = -Sla ] && { echo "aur some-aur-tool unknown-version"; exit; }
echo "yay $*"
EOF
    chmod +x "$BATS_TEST_TMPDIR"/bin/*
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" FZF_DEFAULT_OPTS="--select-1 --exit-0 --query='$2'" \
        run ~/.local/bin/pkg "$1"
    echo "$output"
}

@test "pkg passes the picked package to pacman or yay" {
    pkg_pick install '^extra/cowsay'
    [ "$output" = $'sudo pacman -S -- extra/cowsay\nNot in the dotfiles\' package lists: cowsay' ]
    pkg_pick aur '^aur/some-aur-tool'
    [ "$output" = $'yay -S -- aur/some-aur-tool\nNot in the dotfiles\' package lists: some-aur-tool' ]
    # In the install script, and in system/vars
    for p in ripgrep reflector; do
        pkg_pick remove "^$p$"
        [ "$output" = "sudo pacman -Rns -- $p"$'\n'"Still in the dotfiles' package lists: $p" ]
    done
}

@test "pkg does nothing when nothing is picked" {
    pkg_pick install 'no-such-package-at-all'
    [ "$status" -eq 0 ] && [ -z "$output" ]
}
