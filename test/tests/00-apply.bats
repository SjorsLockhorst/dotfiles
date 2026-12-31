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
    # Not `run`, which adds stderr (age's warnings). Encrypted files are compared but
    # not printed: a failed run once left a private key in the log.
    diff=$(chezmoi diff --no-pager)
    chezmoi diff --no-pager --exclude encrypted
    [ -z "$diff" ]
}

@test "a second apply succeeds and changes nothing" {
    chezmoi apply --no-tty </dev/null
    diff=$(chezmoi diff --no-pager)
    chezmoi diff --no-pager --exclude encrypted
    [ -z "$diff" ]
}

@test "encrypted files are decrypted" {
    [ "$(stat -c %a ~/.ssh/id_ed25519)" = 600 ]
    head -1 ~/.ssh/id_ed25519 | grep -q 'PRIVATE KEY'
}

@test "the SSH key has a passphrase" {
    run ssh-keygen -y -P '' -f ~/.ssh/id_ed25519
    [ "$status" -ne 0 ]
}
