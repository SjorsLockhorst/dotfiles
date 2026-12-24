#!/usr/bin/env bats
# The system playbook itself (system/, Ansible, run by chezmoi apply through
# system-apply). What it sets up is checked where it's used: 10-packages,
# 20-shell (login shell), 60-desktop (GRUB theme, login screen, fingerprint,
# multilib, NPU), 70-services (services, timers, mirrorlist, backups).

@test "a second playbook run changes nothing" {
    run ~/.local/bin/system-apply </dev/null
    echo "$output"
    [ "$status" -eq 0 ]
    grep -qE '^localhost +: .*changed=0 .*failed=0' <<<"$output"
}

@test "GRUB gets allow-discards on an encrypted root, once" {
    # On stand-ins for /etc/default/grub, so a root without LUKS is covered too
    # (rebooted.bats checks the VM's real kernel line).
    d=$BATS_TEST_TMPDIR
    echo 'GRUB_CMDLINE_LINUX="cryptdevice=UUID=1234:root root=/dev/mapper/root"' >"$d/luks"
    echo 'GRUB_CMDLINE_LINUX=""' >"$d/plain"
    cat >"$d/play.yml" <<EOF
- hosts: localhost
  connection: local
  gather_facts: false
  tasks:
    - ansible.builtin.import_tasks: $HOME/.local/share/chezmoi/system/tasks/grub_cmdline.yml
  handlers:
    - name: Regenerate grub.cfg
      ansible.builtin.debug: {msg: regenerate}
EOF
    for f in luks plain; do
        ansible-playbook "$d/play.yml" -e grub_default="$d/$f" -e amdgpu_present=false >/dev/null
        run ansible-playbook "$d/play.yml" -e grub_default="$d/$f" -e amdgpu_present=false
        echo "$output"
        grep -qE '^localhost +: .*changed=0' <<<"$output"
    done
    grep -qx 'GRUB_CMDLINE_LINUX="cryptdevice=UUID=1234:root:allow-discards root=/dev/mapper/root"' "$d/luks"
    grep -qx 'GRUB_CMDLINE_LINUX=""' "$d/plain"
}

@test "GRUB gets amdgpu.sg_display=0 on an AMD GPU, once, unless it's set" {
    d=$BATS_TEST_TMPDIR
    echo 'GRUB_CMDLINE_LINUX="root=/dev/sda2 "' >"$d/amd"
    echo 'GRUB_CMDLINE_LINUX="amdgpu.sg_display=1"' >"$d/set"
    cat >"$d/play.yml" <<EOF
- hosts: localhost
  connection: local
  gather_facts: false
  tasks:
    - ansible.builtin.import_tasks: $HOME/.local/share/chezmoi/system/tasks/grub_cmdline.yml
  handlers:
    - name: Regenerate grub.cfg
      ansible.builtin.debug: {msg: regenerate}
EOF
    for f in amd set; do
        ansible-playbook "$d/play.yml" -e grub_default="$d/$f" -e amdgpu_present=true >/dev/null
        run ansible-playbook "$d/play.yml" -e grub_default="$d/$f" -e amdgpu_present=true
        echo "$output"
        grep -qE '^localhost +: .*changed=0' <<<"$output"
    done
    grep -qx 'GRUB_CMDLINE_LINUX="root=/dev/sda2 amdgpu.sg_display=0"' "$d/amd"
    grep -qx 'GRUB_CMDLINE_LINUX="amdgpu.sg_display=1"' "$d/set"
}
