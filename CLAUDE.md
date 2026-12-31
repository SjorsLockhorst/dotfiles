# Repository: chezmoi dotfiles source

This repo is the **chezmoi source directory** (`~/.local/share/chezmoi`). Files here are
templates/source versions that get **deployed to `$HOME`** by chezmoi. Applications read
the deployed copies, **not** the files in this repo.

## Open work (as of 2026-11-19; delete an item once it's done)
In the repo:
- Run `test/vm/run.sh --save` once: the hyprland phase's renderer test (reads Hyprland's own log)
  and `test/vm/show.sh` haven't been through a full run yet. The saved VM in
  `~/.cache/dotfiles-vm/saved/` came from a run where only that test failed.
- Pin what a fresh install fetches unpinned: the oh-my-zsh installer (`curl | sh` from master),
  yay (AUR HEAD), vim-plug (master). nvm and the omarchy themes are pinned already.
- Optional: an ALT passthrough submap in `dot_config/hypr/hyprland.lua` (Hyprland FAQ), so ALT
  shortcuts reach the VM window of `show.sh`. `mainMod` is ALT; ALT+SHIFT+P and ALT+Escape are
  free. Test it in the VM first.
- Optional: Secure Boot with own keys (`sbctl`). The EFI partition (GRUB) is the only unencrypted
  part; OVMF can test it in the VM.

- Move to the post-quantum age key and a new SSH key (started 2026-12-31). Done: the new age key and
  `id_ed25519` in chezmoi, the SSH agent for GitHub, the new public key on GitHub and every server
  that was online (next to the old one), `test/recovery.sh`, a full `test/vm/run.sh`. Left: other
  machines that use this repo (pull, `chezmoi init`, `chezmoi apply`); then revoke `id_rsa` on GitHub
  and in each server's `authorized_keys` (the storage box may also have it in SSH2 format), and drop
  it from the repo and the tests (`00-apply.bats`, `90-keys.bats`), with `key.txt.age`, the old
  identity and the saved VM.

On the laptop (not in the repo):
- Once a password login shows no keyring prompt, delete the backup
  `~/.local/share/keyrings.bak-2026-11-19` (the keyrings before the merge). The `passwd` line of
  `system/tasks/keyring.yml` is applied.
- Check that the first btrfs scrub (the timer fired 2026-11-18 18:01) finished:
  `sudo journalctl -u btrfs-scrub@-.service`. `/var/lib/btrfs` didn't exist on 2026-11-19.
- Orphans were removed on 2026-11-19 (`go`, `rustup`, `yarn` marked explicit). Stop `-debug`
  builds from coming back: `OPTIONS=(... !debug ...)` in `~/.config/pacman/makepkg.conf` (could be
  a dotfile).
- 6 manual timeshift snapshots from 2025 hold a year-old system: keep "After first install",
  delete the rest.
- Go through `test/out/vm/packages-not-in-dotfiles.txt` (85 packages) before a real reinstall.

## Critical workflow rule

**Editing a file in this repo does NOT change the live config.** The deployed copy under
`$HOME` (e.g. `~/.config/nvim/...`) is unchanged until you run:

```sh
chezmoi apply
```

So after editing any `dot_*` source file here, you MUST `chezmoi apply` before testing the
change with the real application. Skipping this means the app still runs the OLD config and
your tests will silently reflect the un-applied version.

### Path mapping
- Source: `~/.local/share/chezmoi/dot_config/nvim/lua/base/lazy.lua`
- Deployed: `~/.config/nvim/lua/base/lazy.lua`
- `dot_` prefix in source → `.` in the deployed path. `.tmpl` suffix → template-rendered.

### Useful commands
- `chezmoi diff` — preview what `apply` would change (source → deployed).
- `chezmoi apply` — deploy source to `$HOME`.
- `chezmoi apply <target>` — apply a single deployed path, e.g. `chezmoi apply ~/.config/nvim`.
- `chezmoi source-path <deployed-file>` — find the source file for a deployed path.
- `chezmoi managed | grep <x>` — list what chezmoi manages.

> Note: `chezmoi apply` blocks on an interactive prompt (hangs in non-interactive shells)
> when a deployed file was modified since chezmoi last wrote it. Use
> `chezmoi diff --no-pager <file>` to check it first, then `chezmoi apply --force <file>`.
> Pass individual files: `chezmoi diff ~/.config/kitty` (a directory) missed a pending
> change to `~/.config/kitty/kitty.conf`.

> Note: `chezmoi diff <source-path>` reports "not managed" — it expects a **target** (deployed)
> path, not the repo-relative source path. Use `chezmoi diff` with no args, or pass a `~/...` path.

### Files an app rewrites itself
Managing the whole file makes every apply ask "has changed since chezmoi last wrote it". Such files
are `modify_` entries instead: chezmoi gets the live file on stdin and only sets the keys it owns
(no prompt; a hand edit to an owned key is put back). `dot_claude/modify_settings.json` (a jq
script: Claude Code's key order stays) and `dot_config/btop/modify_btop.conf` (a template: the
`chezmoi:modify-template` line inside, and no `.tmpl` suffix, or `.chezmoi.stdin` is missing).

Claude Code has a second config folder: `~/.zshrc.local` runs it with `~/.claude-personal` inside
`~/projects`. chezmoi only manages `~/.claude/settings.json`, so make a change to hooks or plugins
in `~/.claude-personal/settings.json` by hand too.

## State that lives OUTSIDE this repo (not chezmoi-managed)
Some runtime state affects behavior but is not in this repo, so it won't move with `apply`:
- `~/.config/nvim/lazy-lock.json` — lazy.nvim plugin lockfile (pins plugin commits/branches).
  A `branch =` change in `lazy.lua` only takes effect after `chezmoi apply` **and** a lazy
  update (`:Lazy update <plugin>`), which also rewrites this lock.
- `~/.local/share/nvim/lazy/` — installed plugins.
- `~/.local/share/nvim/mason/` — Mason-installed LSP servers / tools / treesitter parsers.

## Neovim config gotchas
- Some plugin `setup()` calls live in `dot_config/nvim/after/plugin/<name>.lua`. Those run
  later and override lazy.lua `opts`, so check there before changing a plugin's opts.
- The colorscheme is NOT set in nvim config: it follows the desktop theme (see Themes).
  Per-colorscheme preferences (e.g. catppuccin integrations) go in `overrides` in
  `dot_config/nvim/lua/base/theme.lua`.

## Encrypted files (age)
- The repo is public, so anyone can keep its encrypted files. They're encrypted only to the
  post-quantum key (`age-keygen -pq`); never add the old X25519 key as a second recipient. A secret
  once encrypted to the old key has to be replaced, not re-encrypted: git history keeps the old file.
- The plain keys live in `~/.config/chezmoi/` (`key-pq.txt`, `key.txt`), never in the repo. Their
  passphrase-protected copies (`key*.txt.age`) are in the repo root; a new machine asks each
  passphrase once (`run_once_before_z-decrypt-private-key.sh.tmpl`).
- An existing machine: pull, `chezmoi init` (regenerates the config, asks only what it doesn't know),
  `chezmoi apply`. An `age` in `PATH` older than 1.3 can't read these files; without one, chezmoi
  uses its built-in age, which can.
- Don't pipe `chezmoi age decrypt --passphrase`: its prompt goes to stdout. Use `--output`.
- `age-keygen` makes post-quantum keys by default since 1.4; an old-style one needs `-pq=false`.
- Tests: `test/tests/90-keys.bats` (in the VM test) recovers a throwaway SSH key with throwaway
  passphrases, as a new machine and as one that only has the old key, and checks that no encrypted
  file is for an old-style key. The VM's own apply doesn't ask: `run.sh` hands it the age keys.
- `test/recovery.sh`, by hand: the same with the real passphrases and the pushed repo, up to a GitHub
  login. Run it after changing a key or passphrase, and before revoking an old key.
- chezmoi's passphrase prompt queries the terminal, and a bare pty garbles the answer: the tests type
  into a private tmux server (`tmux -S <socket> -f /dev/null`, `send-keys`).

## Zsh
- Machine-specific / work-only shell config goes in `~/.zshrc.local` (NOT chezmoi-managed,
  sourced at the end of `dot_zshrc.tmpl`). Setup scripts that append to `~/.zshrc` cause
  drift; move such lines into `~/.zshrc.local`.

## Themes (live switching, omarchy-style)
- `theme-set <name>` / `theme-menu` (SUPER+CTRL+SHIFT+SPACE) / `theme-bg-next`
  (SUPER+CTRL+SPACE) / `theme-list` / `theme-install <git-url>`, all in `dot_local/bin/`.
- Themes use omarchy's format (`colors.toml` + extras). Official ones come from the omarchy repo
  via `.chezmoiexternal.toml` (pinned commit) into `~/.local/share/theme/themes/`. Own themes:
  `dot_config/theme/themes/<name>/`. Community installs: `~/.local/share/theme/installed/`
  (untrusted: their `.lua`/terminal configs are ignored by `theme-render`).
- Per-app templates: `dot_config/theme/templates/*.tpl`, omarchy placeholder syntax
  (`{{ accent }}`, `{{ accent_strip }}`, `{{ mix a b 20% }}`). NOT chezmoi templates (no `.tmpl`).
- `theme-set` renders into `~/.local/state/theme/current/` (runtime state, not managed) and
  reloads apps. App configs only point at `current/` files, so never hardcode colours in them.
- Changing a template only takes effect after `chezmoi apply` (the run_onchange theme-refresh
  script re-renders) or `theme-set --refresh`.
- Own wallpapers: files directly in `dot_config/theme/backgrounds/` go in every theme, those in
  `backgrounds/<theme>/` only in that one. Both are added to the theme's own (yours win on a name clash).
- Obsidian: `theme-set` copies `current/obsidian.css` into every vault (from
  `~/.config/obsidian/obsidian.json`) as the "Omarchy" theme (`.obsidian/themes/Omarchy/`), like
  omarchy does. Pick it once per vault in Obsidian; vault config is not chezmoi-managed.
- rofi variable names can't contain `_` (the whole .rasi silently fails to parse).

## Login screen (SDDM)
- Own theme `desktop` (`util/sddm-theme/`, hyprlock's layout), installed into
  `/usr/share/sddm/themes/desktop` by `system/tasks/sddm.yml`, set in
  `/etc/sddm.conf.d/10-theme.conf` (`/etc/sddm.conf` would win over it: keep `Current=` out of it).
- The greeter runs as user `sddm` and can't read `~` (700). So its colours (template
  `sddm.conf.tpl`) and wallpaper go to `/var/lib/sddm-theme/` (owned by you): `theme-set` and
  `theme-bg-next` copy them there without sudo. The theme's `theme.conf.user` links to it.
- The greeter runs on Xorg at scale 1, so the QML scales by screen height (`s`), not DPI.
- Preview without logging out: `sddm-greeter-qt6 --test-mode --theme <dir>` (a window; logs go to
  the journal, not stderr). Keyboard layout and power buttons stay hidden in test mode.
- `qmllint Main.qml` (`/usr/lib/qt6/bin`) exits non-zero only on real errors; the "unqualified"
  warnings are the greeter's injected `sddm`/`config`/`userModel`.

## Keyring (gnome-keyring)
- The password typed at the login screen unlocks the keyring named `login` (`pam_gnome_keyring`
  in the sddm package's `/etc/pam.d/sddm`). A fingerprint login (Enter, then the finger) gives it no
  password: the keyring stays locked and the first app that wants a secret prompts. hyprlock
  doesn't lock it again, so the fingerprint is fine there and for sudo.
- Keep ONE keyring, `login`, as the default (`~/.local/share/keyrings/default`). Any other keyring
  is never unlocked at login and prompts every session: this machine had a `Default` one (browsers'
  Safe Storage keys, Nextcloud, Proton, ...), merged into `login` on 2026-11-19 by copying each
  item over the Secret Service API (`python-secretstorage`). Apps find their secrets by attributes,
  not by keyring.
- `passwd` changes the keyring's password too (`system/tasks/keyring.yml`). A password changed
  another way leaves the keyring on the old one: then it prompts after every login.
- Diagnosing: gcr-prompter logs `starting password prompt` to the user journal, once per prompt.
  `alpaca` asks for secrets before Hyprland is up; that prompt fails (`cannot open display`) harmlessly.

## SSH
- `~/.ssh/id_ed25519` has a passphrase. For `github.com` only, `~/.ssh/config` uses gcr's agent
  (`gcr-ssh-agent.socket`, `system/tasks/keyring.yml`), which keeps the passphrase in the `login`
  keyring once "Automatically unlock this key" is ticked. Other hosts ask every time.
- That agent offers every key in `~/.ssh` without `ssh-add`, also those of other GitHub accounts:
  a host that uses it needs `IdentitiesOnly yes`, or it can log in as the wrong account. With several
  `IdentityFile`s, the agent's order decides which key goes first, not the config's.
- Hosts that shouldn't be public go in `~/.ssh/config.local` (NOT chezmoi-managed, included first).
- Forget the saved passphrase: `secret-tool clear unique ssh-store:$HOME/.ssh/id_ed25519`, then
  `systemctl --user restart gcr-ssh-agent.service` (the running agent still holds the key).

## Hyprland (Lua config)
- Hyprland 0.57 loads `dot_config/hypr/hyprland.lua` (its log says which file). The `hl.*` API's
  reference is `/usr/share/hypr/stubs/hl.meta.lua`; the wiki is often vague on argument names.
- There is no `hyprland.conf` (removed via `.chezmoiremove`): with both, Hyprland loads the `.lua`
  and the `.conf` is dead weight that still got edited.
- Don't start swaync from the exec line: D-Bus starts `swaync.service` on first use, and both at
  once leave the unit failed (`start-limit-hit`).
- Try Lua live: `hyprctl repl '<code>'` (prints the result), `hyprctl dispatch 'hl.dsp...(...)'`.
- Test without touching the running session: start a nested one hidden on a special workspace,
  `hyprctl dispatch 'hl.dsp.exec_cmd("Hyprland -c <test.lua>", { workspace = "special:nested silent" })'`,
  talk to it with `hyprctl -i <instance>` (`hyprctl instances`), add and remove fake monitors with
  `hyprctl -i <instance> output create headless` / `output remove HEADLESS-<n>`.
- Workspaces per monitor: `workspaces.lua`, set up from `hyprland.lua` (1, 3, 4 on an external
  monitor, 2 on `eDP-1`), on config load and on `monitor.added`/`monitor.removed`.
  `start-workspaces` (ALT+SHIFT+W) opens the apps on them. A second `hl.workspace_rule` for a
  workspace updates its enabled rule; after `set_enabled(false)` it adds another one.
- `chezmoi apply` writes `hyprland.lua` before a new file it `dofile`s, and Hyprland reloads on
  the first write: an error there skips the rest of the file (all keybindings). Wrap such a
  `dofile` in `pcall` (as for `workspaces.lua`) or `hyprctl reload` after the apply.
- An exec rule (`hl.dsp.exec_cmd(cmd, { workspace = "3 silent" })`) only reaches windows of the
  process it starts; a window an already-running app opens lands on the current workspace.
- Window classes: Slack `slack`, Zen `zen`, Obsidian `md.obsidian.Obsidian`.

## Waybar
- Two bars in `dot_config/waybar/config` (compact on `eDP-1`, full on `!eDP-1`); module
  definitions are shared in `modules.json` (via `include`). Variants use `module#name`.
- Font family must be `FantasqueSansM Nerd Font Propo` (a wrong name silently falls back to
  DejaVu and random icon fonts). Use only Material Design icons (U+F0000 range) for even sizes.
- A `group/foo` is styled as `#foo` in CSS (not `#group-foo`).
- mpris `dynamic-len` drops fields that don't fit instead of truncating; use `title-len`/`artist-len`.
- waybar 0.15 custom modules: `{}` in a format next to `{icon}` errors; use `{text}`.
- Reload: `pkill -USR2 -x waybar` (styles/config). Restart detached: `setsid -f waybar`.
  Screenshot to check: `grim -o eDP-1 out.png`.

## Base install (`install/`)
- `install/install.sh <config>` installs Arch from the ISO: partition, LUKS, filesystem, pacstrap,
  GRUB, user. `install/fw13.conf` is this Framework 13 as installed on 2025-11-05 (the pacstrap line
  in `/var/log/pacman.log`), plus `sudo`, `git`, `chezmoi`, `zram-generator`. The script's header
  says how to run it from the ISO; after the first boot: `chezmoi init --apply SjorsLockhorst`.
- One function per step; the config picks the variant (`FILESYSTEM` btrfs|ext4, `ENCRYPTION`
  luks|none). A new variant is a branch in that step's function plus checks in `test/vm/tests/`.
- LUKS2 with PBKDF2 (GRUB can't unlock Argon2 keyslots). `/boot` inside the encrypted root, so GRUB
  asks the passphrase; a keyfile in the initramfs spares a second prompt. The busybox `encrypt` hook
  (a `mkinitcpio.conf.d` drop-in): its `cryptdevice=` form is what `system/tasks/grub_cmdline.yml`
  extends with `allow-discards`.
- Interactive by default (type the disk name, then the passwords). `--unattended` takes them from
  the environment and refuses to run outside a VM.

## Testing a reinstall (VM)
- `test/vm/run.sh [--config <file>] [--base-only] [--remote [url]] [--save] [--keep]` (~20 min,
  `--base-only` ~4): the whole reinstall in QEMU + KVM + OVMF (the VM is in `test/vm/lib.sh`), with
  an NVMe disk with 4K sectors and a 2880x1920 screen like the laptop's. Needs `qemu-desktop`. Five
  phases:
  - install: the latest Arch ISO (checksum and release signature checked, cached in
    `~/.cache/dotfiles-vm`), `install/install.sh` over SSH (the ISO's cloud-init takes the key).
  - base: boot, type the LUKS passphrase at GRUB on the serial console, `test/vm/tests/base.bats`.
  - dotfiles: `test/vm/dotfiles.sh` runs `chezmoi init --apply` with THIS machine's `chezmoi data`
    as prompt answers, then `test/tests/` (the repo in `/src`, the tests in `/tests`, logs in
    `/out`; the age keys in `/run/secrets`, a RAM disk). `--remote` tests the pushed repo instead of
    the working tree.
  - reboot: boot again, `test/vm/tests/rebooted.bats`: what only a real boot shows (TRIM through
    LUKS, GRUB's theme and fonts, the login screen, a timeshift snapshot, the docker group).
  - hyprland: boot on a virgl GPU, log in (a test-only sddm autologin, removed again), then
    `test/vm/tests/hyprland.bats`: it renders with virgl, loads the config without errors, waybar
    runs. Hyprland's wiki calls VMs unsupported and slow: this checks that it works, not how fast.
- Two GPUs (`qemu_machine` in `lib.sh`): a plain VGA for the first four phases, because QMP can
  screenshot it and the firmware then runs GRUB at 2880x1920; virgl for Hyprland, which needs 3D
  acceleration in a VM. QMP can't screenshot what Linux draws on virgl (`no surface`) and the
  firmware falls back to 1280x800 there, so `desktop.png` comes from `grim` in the session.
- Hyprland logs to `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log`, not the journal; its
  `Renderer:` line shows virgl (on the host's Radeon) or a software fallback.
- Debugging: each phase prints ok or FAILED. `test/out/vm/` has every phase's log, the serial
  console, `<phase>-journal.log` and `<phase>-failed-units.log` of every boot, and `grub.png`,
  `login.png`, `desktop.png`, `failed.png` at 2880x1920. `--keep` leaves the VM running where it
  stopped and prints the ssh command. Without it the disk is deleted at the end: after the dotfiles
  phase it holds the decrypted SSH key.
- `--save` keeps a fully passing VM in `~/.cache/dotfiles-vm/saved/` (mode 700; ~9 GB; it holds the
  decrypted SSH key and the age keys, as the laptop does). `test/vm/show.sh` boots it in a window
  (GTK, virgl) and types the LUKS passphrase; log in with the install user and `vm-test-user`. A
  session runs on a throwaway qcow2 layer unless `--persist`. Inside Hyprland, the host's Hyprland
  takes SUPER shortcuts first (Hyprland FAQ: a passthrough submap).
- The apply runs with stdin `/dev/null`, so any script that prompts fails instead of hanging: use
  `--noconfirm` / `set -e` in `.chezmoiscripts`. It's capped at 60m (`APPLY_TIMEOUT`).
- `test/out/vm/packages-not-in-dotfiles.txt` lists packages on this machine a reinstall would miss
  (some only look missing: in the VM they came in as a dependency).
- Test-only differences from the laptop live in `test/vm/hook/run` (`install.sh --post-install`):
  sshd with the test key, passwordless sudo, bats, a working nameserver, makepkg's download
  timeout. Never in `install.sh`.
- QEMU's DNS forwarder only tries the host's first nameserver; when that one is down (192.168.1.19
  at home was), the VM has no DNS. `vm.py dns` picks the first one that answers.
- OVMF copies the firmware console to the serial port, which is how `vm.py type` sees and answers
  GRUB's prompt (`wait=on`, so it can't miss it). The disk has no `bootindex`: the firmware boots the
  entry `grub-install` made, as on the laptop. The NIC has no PXE ROM (`romfile=`).
- Not reproduced: the AMD GPU, fingerprint reader, NPU, Wi-Fi, bluetooth. Services that systemd
  starts with their hardware (bluetooth) are only enabled by the playbook, not started: without
  the hardware a start does nothing and counts as a change every run.
- `test/` is in `.chezmoiignore`, otherwise it would be deployed to `~/test`.
- Scripts in `.chezmoiscripts` run alphabetically per phase (before/after): `00-install-yay` must
  sort before `install-packages`.
- A package a config calls (waybar click, Hyprland bind, script) must be in the install-packages
  lists; one the system config sets up goes in `system/vars/Archlinux.yml` instead (`10-packages`
  checks both). A daemon must be enabled in `system/tasks/services.yml` (a fresh install leaves
  services off; user units go in `run_onchange_after_enable-user-services.sh.tmpl`, and their
  package too: `alpaca-proxy` once wasn't, which stopped the whole apply). Except a user unit whose
  package the playbook installs: that script runs before the playbook, so the playbook enables it
  (`become: false`, `scope: user`), like `lemond` in `system/tasks/npu.yml`. AUR-only packages
  (e.g. blueberry) go in the yay step.
- `install-packages` passes only what `pacman -T` reports missing to `pacman -S`/`yay -S`. Never
  `-S --needed` the whole list: that upgrades every listed package with a newer version (a partial
  upgrade; yay rebuilds AUR ones), so each apply upgraded things. Upgrades are `yay -Syu`, by hand.

## System config (Ansible)
- Goal: an Arch base install plus `chezmoi init --apply` gives a working machine (`test/vm/run.sh`
  is that, in a VM).
- Everything root-owned outside `$HOME` (system services, `/etc` files, GRUB, the login screen,
  fingerprint login, Steam's multilib repo, the NPU, timeshift and autosnap, reflector, the borg
  timer, the login shell) is the Ansible playbook in `system/`: `site.yml`, one `tasks/<area>.yml`
  per area, files in `files/`. chezmoi's FAQ leaves system config to a config management tool.
  `system/` is in `.chezmoiignore`.
- Turning on multilib triggers a full `pacman -Syu` (Arch has no partial upgrades) before the
  package step. Steam's virtual dependencies (Vulkan, libgl, font) are pinned in `vars/`, since
  `--noconfirm` would take the first provider.
- The NPU part runs only where both `/sys/bus/pci/drivers/amdxdna` and `/dev/accel/accel0` exist:
  an NPU this machine can use, so not in the VM. The laptop's `system-apply --check --diff` covers
  it. Fingerprint enrolment stays manual (`fprintd-enroll`).
- Kernel parameters go in `system/tasks/grub_cmdline.yml` (never by hand in `/etc/default/grub`:
  `amdgpu.sg_display=0` was once, and got dropped). It's added where `/sys/bus/pci/drivers/amdgpu`
  exists (`amdgpu_present`): a workaround for display-memory errors on this laptop, not in the VM.
- The packages the playbook sets up are in `system/vars/<os_family>.yml` (installed first, in one
  `ansible.builtin.package` call, so names can differ per OS). The general tool lists, AUR packages
  (yay's sudo needs a terminal, which Ansible doesn't give it), `ansible` itself and user-level setup
  stay in `.chezmoiscripts`. `ansible`, not `ansible-core`: the pacman module is in community.general.
- Debian isn't maintained: there the playbook only runs for the borg timer (`vars/Debian.yml` is
  empty), and the Debian scripts in `.chezmoiscripts` stay as they are.
- `system-apply` (`dot_local/bin`) runs it with the chezmoi settings it reads (`hyprland`, `backup`,
  `zsh`) and asks for the sudo password when it has a terminal. `run_onchange_after_system.sh.tmpl`
  calls it on apply when `system/`, `util/borg-backup/`, `util/sddm-theme/` or those settings
  change. It sorts before `theme-refresh`, which fills `/var/lib/sddm-theme` once the playbook made it.
- `system-apply --check --diff` shows what it would change: the drift check `chezmoi diff` can't do
  for `/etc`.
- Every task must be idempotent (a second run reports `changed=0`, tested): commands need
  `creates:` or `changed_when:`. Read-only lookups need `check_mode: false`, or `--check` can't see
  the system.
- `--check` only pretends to create folders and unit files, so a task that writes into one (or
  enables one) made earlier in the same run fails there: give it
  `when: not (ansible_check_mode and <that task's register> is changed)`. The same goes for
  packages: when `--check` finds some to install, `previewing_installs` skips the areas that need them.
- `grub-mkconfig` and the first reflector run are handlers: they run only when their inputs changed,
  and `grub-mkconfig` only where `/boot/grub/grub.cfg` exists (GRUB is the bootloader).
- Tests: the VM test's dotfiles phase runs the playbook through `chezmoi init --apply`.
  `60-desktop` and `70-services` check what it set up; `80-system.bats` that a second run changes
  nothing, and the `allow-discards` and `amdgpu.sg_display=0` edits on stand-in files;
  `test/vm/tests/rebooted.bats` what a reboot shows. Hardware the VM lacks (NPU, fingerprint
  reader, GPU): `system-apply --check --diff` on the laptop.

## Arch news (informant)
- informant's pacman hook stops an upgrade (`pacman -Syu`, `yay -Syu`) while there is unread Arch
  news. One item: it's printed and marked read, so run the upgrade again. More: `sudo informant read`
  first. Plain installs aren't checked, and without network it lets the upgrade through.
- `system/tasks/informant.yml` marks the news that's already out as read, once (while
  `/var/lib/informant.dat` is empty), or the first upgrade would stop on old items.
- Don't join the `informant` group to skip the sudo: root unpickles that group-writable file, so
  whoever can write it can become root.

## Browsing packages (`pkg`)
- `pkg install|aur|remove` (`dot_local/bin/executable_pkg`): fzf over pacman and yay, after omarchy's
  `omarchy-pkg-*`. SUPER+P (`pkg menu`) picks the mode with rofi and opens a terminal.
- No `--noconfirm`, unlike omarchy: it would skip yay's PKGBUILD review and the list of
  dependencies `-Rns` takes along.
- It ends by naming picks that aren't in the dotfiles' package lists (or, removed, still are).
- Test it without a terminal: `FZF_DEFAULT_OPTS="--select-1 --exit-0 --query='...'"`, with `sudo`/`yay` stubs
  in `PATH` (`test/tests/40-tools.bats`).

## Backups (borg)
- One-time setup (borgbackup user, keys, repos, `/home/borgbackup/backup_<target>.sh`) is done by the
  `dot_playbooks/` ansible playbooks, run by hand. Not part of `chezmoi apply`.
- Scheduling: `system/tasks/borg_timer.yml` installs `util/borg-backup/` (timer, service, runner)
  into `/etc` and `/usr/local/bin` (only when `backup = true`). Schedule: `OnCalendar=` in
  `borg-backup.timer`.
- The runner TCP-checks each target's host:port (parsed from `BORG_REPO`) and logs a skip when it's
  unreachable or not set up: `journalctl -u borg-backup -p warning`.
- The runner writes `/var/lib/borg-backup/<target>.json` (last attempt, result, last success);
  `waybar-backup` (`custom/backup`, next to updates) reads it. Hidden via `exec-if` until the runner
  is installed. `run_backup` goes through the runner, so manual runs update the status too.

## Testing the borg playbooks (Docker mocks)
- `test/borg/run.sh [--keep]` (~6 min after the first build) runs the 3 playbooks unchanged on an Arch
  client against a mock NAS and a mock Hetzner storage box, then backups through the real
  `borg-backup-run`. Scenario "fresh": setup + tests, a re-run + tests, then the NAS stopped.
  Scenario "upgrade": setup with the playbooks of `OLD_REV` (how the laptop was set up) + a backup,
  then the current ones + tests. Re-runs type a wrong passphrase: the saved one must be kept.
  Logs: `test/out/borg/`.
- Playbook layout: the per-target borg steps (passphrase, repo check/init, settings, backup script
  from `templates/backup.sh.j2`) are shared in `dot_playbooks/tasks/borg_repo.yml`.
- The mocks copy the real machines, read by `test/borg/probe-nas.sh` / `probe-storagebox.sh`
  (read-only, run them by hand). Re-probe and update the mocks when the NAS (OMV 6, Debian 11) is upgraded.
- The compose network is `internal`: otherwise a stopped mock's name resolves to the REAL machine
  (`nas.home.lan` did, once).
- Prompts are answered by `client/drive.exp` in a pty. Piped stdin makes ansible's `pause` continue
  with an EMPTY answer (an empty borg passphrase). `pause` also drops input typed right after its
  prompt. No `#` comments inside a Tcl `expect { }` block: they're read as patterns.
- Storage box: sub-account = its own container (and hostname) with `backups/<host>` mounted as `/home`.
  The real box accepts a 666 `authorized_keys` (mock: `StrictModes no`); `;` fails but `&&` works.
  Not confirmed on the real box yet: whether it enforces `command=` in `authorized_keys`.

## Snapshots (timeshift)
- Daily snapshots (keep 5): `system/tasks/timeshift.yml` writes `/etc/timeshift/timeshift.json` and
  `/etc/cron.d/timeshift-hourly` exactly as the GUI's setup does, only when timeshift isn't set up
  yet (so GUI changes stick) and `/` is btrfs.
- Timeshift schedules via cron: cronie must be enabled (in `system/tasks/services.yml`), or nothing
  happens.
- Pre-upgrade snapshots come from `timeshift-autosnap` (pacman hook, own config in
  `/etc/timeshift-autosnap.conf`, keeps its newest 3). Scheduled and autosnap snapshots never prune
  each other's.
- `waybar-backup` also shows timeshift, read without root from `/boot/grub/grub-btrfs.cfg` (kept up
  to date by grub-btrfsd; lists each snapshot's date, tag and comment). `timeshift --list` needs root.
