# Reticle Shell

An Apple-minimalist Dynamic Island desktop shell for **Hyprland 0.57.2+ (Lua)** and **Quickshell v0.3+**, built for **CachyOS / Arch Linux** workstations, laptops, and 2-in-1 convertibles.

## Highlights

- **Dynamic Island Architecture:** Pure `#000000` capsules with fluid minimal, extended, expanded, and floating detached stages.
- **Native System Controls:** Control Center, App Launcher, Wallpaper Carousel, Clipboard History, Screenshot & Annotation Studio, Polkit Auth Overlay, Power Overlay, Brightness & Keyboard Backlight HUD, Reticle Settings, and Reticle Shell Center.
- **Unified Theme Engine:** Dark/Light mode with wallpaper-derived Material You accents (`matugen`) propagated across Quickshell, Hyprland borders, Qt6ct, KDE/Dolphin (`ReticleDynamic`), GTK 3/4, terminals, and Reticle Greeter.
- **2-in-1 Hardware & Touch:** Auto-rotation (`iio-sensor-proxy`), Wacom stylus radial menu, Wayland `zwp_input_method_v2` on-screen keyboard focus helper, and ThinkPad battery charge threshold support.
- **Reproducible System Setup:** Zero-interaction installer (`install.sh`), declarative manifest (`assets/INSTALL_MANIFEST.json`), `pacman` post-transaction sync hook, and bundled self-diagnostics (`reticle-doctor`).

---

## One-Command Install

Clone the repository and run the zero-interaction installer (prompts once upfront for `sudo`):

```bash
git clone https://github.com/kaounasnik/reticle-shell.git ~/reticle-shell && cd ~/reticle-shell && ./install.sh
```

Then **reboot** into Reticle Greeter and log in to Hyprland.

### Installer Options

| Flag | Purpose |
| --- | --- |
| `./install.sh` | Full zero-interaction install (packages, Noctalia eviction, uinput/udev, greetd, user configs, OSK helper, dark theme, pacman hook, and `reticle-doctor`). |
| `./install.sh --dry-run` | Preview every action cleanly without modifying disk or prompting for `sudo`. |
| `./install.sh --skip-packages` | Skip Noctalia removal and `pacman` / AUR package installation. |
| `./install.sh --skip-greeter` | Skip `greetd` and `/usr/share/reticle-greeter` deployment. |
| `./install.sh --no-doctor` | Skip automatic `reticle-doctor` check at the end of installation. |

---

## Fresh CachyOS / Arch Install Notes

- **CachyOS Hyprland Preset (with Noctalia):** `install.sh` automatically detects conflicting Noctalia packages (`cachyos-hypr-noctalia`, `noctalia`, `noctalia-greeter`, `noctalia-qs`), disables their units, backs up `~/.config/hypr/`, removes the conflicting packages cleanly before installing vanilla `quickshell`, and patches `~/.config/hypr/hyprland.lua` with `pcall(require, ...)` hooks while deduplicating inline Reticle layer rules.
- **Minimal CachyOS / Bare Arch (No Hyprland Preset):** If `~/.config/hypr/hyprland.lua` does not exist yet, `scripts/reticle-sync-configs` installs a clean canonical fallback `hyprland.lua` that loads every `reticle-*.lua` module safely and starts `reticle-shell-launch`.
- **Headless TTY Installs:** When run from a bare TTY without `WAYLAND_DISPLAY` or `DBUS_SESSION_BUS_ADDRESS`, `install.sh` writes all on-disk configs cleanly and drops `~/.config/reticle/.first-login-pending`. On your first graphical login, `reticle-shell-launch` automatically applies `gsettings`, `Bibata-Modern-Ice` cursor, hardware-detected touchpad/stylus rules, and `hyprctl reload`, then removes the marker file.
- **Non-CachyOS Arch Repos:** If `awww` is unavailable in sync repos, `install.sh` falls back to `swww`. If `quickshell` is unavailable in sync repos, it falls back to `quickshell-git` via `paru` or `yay` as the target user.
- **Upgrades (`pacman -Syu`):** `/etc/pacman.d/hooks/99-reticle-sync.hook` automatically re-verifies `/usr/share/reticle-greeter` permissions, `greetd` configs, `tmpfiles.d`, and `uinput`/battery `udev` rules after `hyprland`, `quickshell`, or `greetd` upgrades without touching user configs. To pull updated Reticle repo configs anytime:

```bash
./scripts/reticle-sync-configs --upgrade
```

---

## Diagnostics (`reticle-doctor`)

Reticle Shell bundles a standalone zero-dependency diagnostic script symlinked to `~/.local/bin/reticle-doctor`.

```bash
# Auto-detects --live inside Hyprland or --post-install in a TTY
reticle-doctor

# TTY-safe verification right after install.sh (marks graphical checks as SKIP)
reticle-doctor --post-install

# Full live runtime verification after rebooting into Reticle Shell
reticle-doctor --live

# Machine-readable compact JSON report
reticle-doctor --json
```

### Check Suites

1. **Packages & Toolchain:** Hyprland, `start-hyprland`, `qs` ownership check, `awww`/`swww`, `matugen`, ImageMagick, FFmpeg, `wf-recorder`, `qt6-multimedia-ffmpeg`, screenshot/clipboard/OCR tools, Python bindings (`evdev`, `dbus`, `gi`, `PIL`), compiled `~/.local/bin/reticle-osk-focus`, `Bibata-Modern-Ice`, and Nerd Fonts.
2. **System Services & Greeter:** `greetd.service` enabled, zero conflicting display managers, `/etc/greetd/{config.toml,environments,hyprland-greeter.conf}`, `greeter` read permissions, `iio-sensor-proxy`, `power-profiles-daemon`, and `99-reticle-sync.hook`.
3. **Input, uinput & Hardware:** `input` group membership, `/etc/modules-load.d/uinput.conf`, `/etc/udev/rules.d/99-reticle-input.rules`, `/dev/uinput` (`0660 root:input`), and battery threshold rule (graceful `SKIP` on non-ThinkPad hardware).
4. **Manifest, Binaries, Syntax & Ownership:** Valid `INSTALL_MANIFEST.json`, all `~/.local/bin/reticle-*` symlinks executable, zero root-owned user config files, `luac -p` on all `~/.config/hypr/*.lua`, `py_compile` on all `quickshell/reticle/scripts/*.py`, `reticle-layers.lua` loaded, and zero foreign `/home/<other-user>` paths.
5. **Theme Engine:** Valid `theme.json`, `ReticleDynamic` in `kdeglobals` and `dolphinrc`, expanded `qt6ct.conf`, and GTK 3/4 `colors.css` + `settings.ini`.
6. **Live Session (`--live`):** Empty `hyprctl configerrors`, running `qs -c reticle`, `org.freedesktop.Notifications` owned by `qs`, zero duplicate `reticle_*` daemons, clean Quickshell log tail, and `.first-login-pending` cleared.

At the bottom of every run, `reticle-doctor` prints a compact **`RETICLE DOCTOR FEEDBACK BLOCK`** listing only `[FAIL]` and `[WARN]` items for quick troubleshooting or bug reports.
