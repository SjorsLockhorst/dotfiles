#!/usr/bin/env bats
# The bootstrap itself: a non-interactive `chezmoi init --apply` on a fresh install.

@test "chezmoi init --apply succeeds" {
    cat /out/apply.log
    [ "$(cat /out/apply.status)" -eq 0 ]
}

@test "chezmoi manages the dotfiles" {
    [ "$(chezmoi managed | wc -l)" -gt 50 ]
    [ -f ~/.zshrc ]
}

@test "the deployed files match the source (chezmoi verify)" {
    chezmoi verify
}

@test "nothing left to apply (chezmoi diff is empty)" {
    run chezmoi diff --no-pager
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a second apply succeeds and changes nothing" {
    chezmoi apply --no-tty </dev/null
    run chezmoi diff --no-pager
    [ -z "$output" ]
}

@test "encrypted files are decrypted" {
    for key in id_ed25519 id_rsa; do
        [ "$(stat -c %a ~/.ssh/$key)" = 600 ]
        head -1 ~/.ssh/$key | grep -q 'PRIVATE KEY'
    done
}

@test "the SSH key has a passphrase" {
    run ssh-keygen -y -P '' -f ~/.ssh/id_ed25519
    [ "$status" -ne 0 ]
}
