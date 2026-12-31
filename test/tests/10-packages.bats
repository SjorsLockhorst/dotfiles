#!/usr/bin/env bats
# Every package the dotfiles ask for is actually installed: the install script's
# and the system playbook's (system/vars/Archlinux.yml).
load helpers

setup_file() {
    # A part that finds nothing fails here, instead of leaving a shorter list
    set -o pipefail
    # Render the install script with this machine's settings and pull the package
    # names out of its `install ...` and `missing ...` lines (pacman's and yay's).
    {
        chezmoi execute-template \
            <~/.local/share/chezmoi/.chezmoiscripts/run_onchange_before_install-packages.sh.tmpl \
            | grep -oE '^install .*|<\(missing [^)]*' | sed -E 's/^(install|<\(missing) //' \
            | tr ' ' '\n' | grep -E '^[a-z0-9][a-z0-9@._+-]*$'
        # npu: only with an AMD NPU, as in site.yml
        python3 -c '
import os, sys, yaml
p = yaml.safe_load(open(sys.argv[1]))["system_packages"]
npu = os.path.isdir("/sys/bus/pci/drivers/amdxdna") and os.path.exists("/dev/accel/accel0")
print("\n".join(p["base"] + (p["desktop"] if sys.argv[2] == "true" else []) + (p["npu"] if npu else [])))
' ~/.local/share/chezmoi/system/vars/Archlinux.yml "$(data hyprland)"
    } | sort -u >"$BATS_FILE_TMPDIR/packages"
}

@test "the install script lists packages" {
    # One of pacman's, one of the playbook's
    for p in tmux reflector; do grep -qx "$p" "$BATS_FILE_TMPDIR/packages"; done
    # And yay's, where there are any
    [ "$(data hyprland)" = false ] || grep -qx zen-browser-bin "$BATS_FILE_TMPDIR/packages"
}

@test "yay is installed" {
    command -v yay
}

@test "all packages from the install script are installed" {
    missing=()
    while read -r pkg; do
        pacman -Q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done <"$BATS_FILE_TMPDIR/packages"
    [ ${#missing[@]} -eq 0 ] || { echo "missing: ${missing[*]}"; false; }
}
