#!/usr/bin/env bash
set -euo pipefail

# Reticle Shell — Zero-Interaction End-to-End System Installer (Phase 11)
# Reproducibly installs Reticle Shell on fresh CachyOS / Arch Linux or upgrades
# existing installations without manual configuration steps.
#
# Usage:
#   ./install.sh [--dry-run] [--skip-packages] [--skip-greeter] [--no-doctor]

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

DRY_RUN=0
SKIP_PACKAGES=0
SKIP_GREETER=0
NO_DOCTOR=0
SUDO_KEEPALIVE_PID=""

usage() {
    cat <<'EOF'
Reticle Shell — Zero-Interaction System Installer

Usage:
  ./install.sh [options]

Options:
  --dry-run         Print every installation action cleanly without modifying disk
  --skip-packages   Skip Noctalia removal and pacman/AUR package installation
  --skip-greeter    Skip greetd and /usr/share/reticle-greeter deployment
  --no-doctor       Skip automatic reticle-doctor verification at the end
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --skip-packages)
            SKIP_PACKAGES=1
            shift
            ;;
        --skip-greeter)
            SKIP_GREETER=1
            shift
            ;;
        --no-doctor)
            NO_DOCTOR=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf '[ERROR] Unknown argument: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

# Formatting helpers (TTY-safe monochrome accents)
if [[ -t 1 ]]; then
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'
    C_GREEN=$'\033[32m'
    C_YELLOW=$'\033[33m'
    C_RED=$'\033[31m'
    C_CYAN=$'\033[36m'
    C_RESET=$'\033[0m'
else
    C_BOLD="" C_DIM="" C_GREEN="" C_YELLOW="" C_RED="" C_CYAN="" C_RESET=""
fi

step_hdr() {
    printf '\n%s[%s]%s %s%s%s\n' "$C_CYAN" "$1" "$C_RESET" "$C_BOLD" "$2" "$C_RESET"
}

info()  { printf '  %sINFO%s  %s\n' "$C_DIM" "$C_RESET" "$*"; }
ok()    { printf '  %sOK%s    %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '  %sWARN%s  %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err()   { printf '  %sFAIL%s  %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

cleanup() {
    if [[ -n "$SUDO_KEEPALIVE_PID" ]] && kill -0 "$SUDO_KEEPALIVE_PID" 2>/dev/null; then
        kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

# =============================================================================
# 1. RESOLVE TARGET_USER & TARGET_HOME SAFELY
# =============================================================================
resolve_target_user() {
    local cand="${RETICLE_TARGET_USER:-${SUDO_USER:-${USER:-}}}"
    if [[ -n "$cand" && "$cand" != "root" ]] && id "$cand" >/dev/null 2>&1; then
        printf '%s\n' "$cand"
        return 0
    fi

    local ln=""
    ln="$(logname 2>/dev/null || true)"
    if [[ -n "$ln" && "$ln" != "root" ]] && id "$ln" >/dev/null 2>&1; then
        printf '%s\n' "$ln"
        return 0
    fi

    # Fallback: first regular login user with UID 1000..60000
    local first_user=""
    first_user="$(getent passwd | awk -F: '$3 >= 1000 && $3 <= 60000 && $7 !~ /(nologin|false|sync)$/ { print $1; exit }')"
    if [[ -n "$first_user" ]]; then
        printf '%s\n' "$first_user"
        return 0
    fi

    return 1
}

step_hdr "1/8" "Resolving target user & privileges"

if ! TARGET_USER="$(resolve_target_user)"; then
    err "Could not resolve a non-root target user. Set RETICLE_TARGET_USER=<user> and retry."
    exit 1
fi

TARGET_PASSWD="$(getent passwd "$TARGET_USER" || true)"
TARGET_HOME="$(printf '%s' "$TARGET_PASSWD" | cut -d: -f6)"
TARGET_GID="$(printf '%s' "$TARGET_PASSWD" | cut -d: -f4)"
TARGET_GROUP="$(getent group "$TARGET_GID" | cut -d: -f1 || printf '%s' "$TARGET_USER")"

if [[ -z "$TARGET_HOME" || ! -d "$TARGET_HOME" ]]; then
    err "Resolved home directory for '$TARGET_USER' does not exist: ${TARGET_HOME:-<empty>}"
    exit 1
fi

ok "Target user: ${TARGET_USER} (group: ${TARGET_GROUP}, home: ${TARGET_HOME})"
ok "Repository:  ${REPO_ROOT}"
if [[ "$DRY_RUN" -eq 1 ]]; then
    warn "DRY-RUN mode enabled — zero changes will be written to disk."
fi

# Authenticate sudo once upfront if not root (skipped in --dry-run)
if [[ "$DRY_RUN" -eq 0 && "$EUID" -ne 0 ]]; then
    if ! command -v sudo >/dev/null 2>&1; then
        err "sudo is required when not running as root."
        exit 1
    fi
    info "Authenticating sudo once for system installation steps..."
    sudo -v
    (
        while true; do
            sleep 50
            kill -0 "$$" 2>/dev/null || exit 0
            sudo -n true 2>/dev/null || exit 0
        done
    ) &
    SUDO_KEEPALIVE_PID="$!"
fi

run_root() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '  %s[DRY-RUN root]%s' "$C_DIM" "$C_RESET"
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    if [[ "$EUID" -eq 0 ]]; then
        "$@"
    else
        sudo -- "$@"
    fi
}

run_user() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '  %s[DRY-RUN %s]%s' "$C_DIM" "$TARGET_USER" "$C_RESET"
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    if [[ "$EUID" -ne 0 && "$(id -un)" == "$TARGET_USER" ]]; then
        "$@"
    else
        local env_args=(
            "HOME=${TARGET_HOME}"
            "USER=${TARGET_USER}"
            "LOGNAME=${TARGET_USER}"
            "PATH=${TARGET_HOME}/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/bin"
        )
        for var in WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR XDG_CONFIG_HOME; do
            if [[ -n "${!var:-}" ]]; then
                env_args+=("${var}=${!var}")
            fi
        done
        if [[ "$EUID" -eq 0 ]]; then
            sudo -u "$TARGET_USER" env "${env_args[@]}" "$@"
        else
            sudo -u "$TARGET_USER" env "${env_args[@]}" "$@"
        fi
    fi
}

# =============================================================================
# 2. CLEAN NOCTALIA CONFLICT REMOVAL (BEFORE INSTALLING VANILLA QUICKSHELL)
# =============================================================================
step_hdr "2/8" "Checking for conflicting Noctalia packages & services"

NOCTALIA_CANDIDATES=(
    cachyos-hypr-noctalia
    noctalia
    noctalia-greeter
    noctalia-qs
)

INSTALLED_NOCTALIA=()
if command -v pacman >/dev/null 2>&1; then
    for pkg in "${NOCTALIA_CANDIDATES[@]}"; do
        if pacman -Qq "$pkg" >/dev/null 2>&1; then
            INSTALLED_NOCTALIA+=("$pkg")
        fi
    done
fi

if [[ "$SKIP_PACKAGES" -eq 1 ]]; then
    info "Skipped Noctalia package removal (--skip-packages)."
elif [[ ${#INSTALLED_NOCTALIA[@]} -eq 0 ]]; then
    ok "No conflicting Noctalia packages installed."
else
    info "Detected Noctalia package(s): ${INSTALLED_NOCTALIA[*]}"

    # Disable any Noctalia system units
    if command -v systemctl >/dev/null 2>&1; then
        while IFS= read -r unit; do
            [[ -n "$unit" ]] || continue
            info "Disabling system unit: ${unit}"
            run_root systemctl disable --now "$unit" >/dev/null 2>&1 || true
        done < <(systemctl list-unit-files --no-legend --no-pager 2>/dev/null | awk 'tolower($1) ~ /noctalia/ { print $1 }' || true)

        # Disable any Noctalia user units if a D-Bus session is reachable
        if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
            while IFS= read -r uunit; do
                [[ -n "$uunit" ]] || continue
                info "Disabling user unit: ${uunit}"
                run_user systemctl --user disable --now "$uunit" >/dev/null 2>&1 || true
            done < <(run_user systemctl --user list-unit-files --no-legend --no-pager 2>/dev/null | awk 'tolower($1) ~ /noctalia/ { print $1 }' || true)
        else
            info "User systemd unit check deferred to first graphical login (no D-Bus session)."
        fi
    fi

    # Back up pre-existing ~/.config/hypr/ before replacing Noctalia stack
    HYPR_LIVE_DIR="${TARGET_HOME}/.config/hypr"
    HYPR_PRE_BACKUP="${HYPR_LIVE_DIR}/backup-pre-reticle"
    if [[ -d "$HYPR_LIVE_DIR" && ! -d "$HYPR_PRE_BACKUP" ]]; then
        info "Backing up pre-existing ${HYPR_LIVE_DIR} -> ${HYPR_PRE_BACKUP}"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '  %s[DRY-RUN %s]%s copy %s -> %s\n' "$C_DIM" "$TARGET_USER" "$C_RESET" "$HYPR_LIVE_DIR" "$HYPR_PRE_BACKUP"
        else
            run_user bash -c '
                set -euo pipefail
                src="$1"; dst="$2"
                tmp="$(mktemp -d)"
                cp -a "$src"/. "$tmp"/
                mkdir -p "$dst"
                cp -a "$tmp"/. "$dst"/
                rm -rf "$tmp"
            ' _ "$HYPR_LIVE_DIR" "$HYPR_PRE_BACKUP"
        fi
    fi

    # Remove conflicting Noctalia packages cleanly before installing vanilla quickshell
    info "Removing conflicting Noctalia packages: ${INSTALLED_NOCTALIA[*]}"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        run_root pacman -Rns --noconfirm "${INSTALLED_NOCTALIA[@]}"
    else
        if ! run_root pacman -Rns --noconfirm "${INSTALLED_NOCTALIA[@]}"; then
            warn "pacman -Rns hit reverse dependencies; falling back to pacman -Rdd for clean replacement with quickshell/reticle-greeter."
            run_root pacman -Rdd --noconfirm "${INSTALLED_NOCTALIA[@]}"
        fi
    fi
    ok "Noctalia conflict removal complete."
fi

# =============================================================================
# 3. CURATED RETICLE PACKAGE INSTALLATION
# =============================================================================
step_hdr "3/8" "Installing curated Reticle Shell packages"

CORE_PACKAGES=(
    # Shell & Compositor
    hyprland hypridle hyprsunset greetd quickshell fish alacritty kitty dolphin fastfetch
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    # Wallpaper, Theme, Qt & Fonts
    awww imagemagick matugen adw-gtk-theme breeze-icons qt6ct bibata-cursor-theme
    ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols noto-fonts noto-fonts-emoji fontconfig
    # Media & Recording
    ffmpeg qt6-multimedia qt6-multimedia-ffmpeg wf-recorder playerctl cava
    # Screenshots, Clipboard, OCR & Tools
    grim slurp satty hyprpicker wl-clipboard cliphist jq tesseract tesseract-data-eng
    tesseract-data-ell zbar fortune-mod brightnessctl libnotify blueman
    power-profiles-daemon pwvucontrol btop ddcutil pciutils jp2a
    # Desktop Plumbing & Portals
    networkmanager bluez-utils wireplumber libpulse upower glib2 dbus polkit
    xdg-utils xdg-user-dirs desktop-file-utils gtk3 at-spi2-core git
    # 2-in-1 Touch, Stylus & Python/C Build
    iio-sensor-proxy python-evdev python-dbus python-gobject python-pillow
    libwacom gcc pkgconf wayland
)

if [[ "$SKIP_PACKAGES" -eq 1 ]]; then
    info "Skipped package installation (--skip-packages)."
elif ! command -v pacman >/dev/null 2>&1; then
    warn "pacman not found — skipping package installation."
else
    if [[ "$DRY_RUN" -eq 0 ]]; then
        info "Refreshing pacman sync databases..."
        run_root pacman -Sy --noconfirm
    else
        info "Would refresh pacman sync databases (pacman -Sy --noconfirm)."
    fi

    AVAILABLE_PKGS=()
    MISSING_PKGS=()
    NEED_QUICKSHELL_AUR=0

    declare -A SYNC_DB_PKGS=()
    while IFS= read -r _p; do
        [[ -n "$_p" ]] && SYNC_DB_PKGS["$_p"]=1
    done < <(pacman -Slq 2>/dev/null || true)

    pkg_in_sync_repo() {
        local p="$1"
        [[ -n "${SYNC_DB_PKGS[$p]:-}" ]] && return 0
        pacman -Si "$p" >/dev/null 2>&1
    }

    for pkg in "${CORE_PACKAGES[@]}"; do
        if pkg_in_sync_repo "$pkg"; then
            AVAILABLE_PKGS+=("$pkg")
        elif [[ "$pkg" == "awww" ]]; then
            if pkg_in_sync_repo swww; then
                info "Sync repo lacks 'awww'; falling back to 'swww'."
                AVAILABLE_PKGS+=("swww")
            else
                warn "Neither 'awww' nor 'swww' found in sync repos; skipping wallpaper daemon package."
                MISSING_PKGS+=("awww")
            fi
        elif [[ "$pkg" == "quickshell" ]]; then
            info "Sync repo lacks 'quickshell'; will install 'quickshell-git' via AUR helper as ${TARGET_USER}."
            NEED_QUICKSHELL_AUR=1
        else
            warn "Optional package not found in sync repos (skipping): ${pkg}"
            MISSING_PKGS+=("$pkg")
        fi
    done

    if [[ ${#AVAILABLE_PKGS[@]} -gt 0 ]]; then
        info "Installing ${#AVAILABLE_PKGS[@]} official sync packages via pacman -S --needed --noconfirm..."
        run_root pacman -S --needed --noconfirm "${AVAILABLE_PKGS[@]}"
        ok "Official sync packages installed (${#AVAILABLE_PKGS[@]} packages)."
        if command -v fc-cache >/dev/null 2>&1; then
            info "Refreshing fontconfig cache (fc-cache -f)..."
            run_user fc-cache -f || true
        fi
    fi

    if [[ "$NEED_QUICKSHELL_AUR" -eq 1 ]]; then
        AUR_HELPER=""
        if command -v paru >/dev/null 2>&1; then
            AUR_HELPER="paru"
        elif command -v yay >/dev/null 2>&1; then
            AUR_HELPER="yay"
        fi
        if [[ -n "$AUR_HELPER" ]]; then
            info "Installing quickshell-git via ${AUR_HELPER} as ${TARGET_USER}..."
            run_user "$AUR_HELPER" -S --needed --noconfirm quickshell-git
            ok "Installed quickshell-git via ${AUR_HELPER}."
        else
            warn "Neither paru nor yay is installed; install 'quickshell-git' manually from AUR."
        fi
    fi

    if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
        warn "Skipped unavailable optional packages: ${MISSING_PKGS[*]}"
    fi
fi

# =============================================================================
# 4. INPUT, UINPUT, SENSORS & HARDWARE PROVISIONING (ZERO INTERACTION)
# =============================================================================
step_hdr "4/8" "Provisioning input group, uinput, udev rules & hardware services"

run_root usermod -aG input "$TARGET_USER"
run_root modprobe uinput || warn "modprobe uinput returned non-zero (will load on next boot via /etc/modules-load.d/uinput.conf)."

run_root install -Dm644 "${REPO_ROOT}/assets/modules-load/uinput.conf" /etc/modules-load.d/uinput.conf
run_root install -Dm644 "${REPO_ROOT}/assets/udev/99-reticle-input.rules" /etc/udev/rules.d/99-reticle-input.rules
run_root install -Dm644 "${REPO_ROOT}/assets/udev/99-reticle-battery-thresholds.rules" /etc/udev/rules.d/99-reticle-battery-thresholds.rules

if command -v udevadm >/dev/null 2>&1; then
    run_root udevadm control --reload-rules
    run_root udevadm trigger --subsystem-match=misc --sysname-match=uinput
    run_root udevadm trigger --subsystem-match=power_supply
fi

if command -v systemctl >/dev/null 2>&1; then
    for svc in iio-sensor-proxy.service power-profiles-daemon.service bluetooth.service NetworkManager.service; do
        if systemctl list-unit-files "$svc" --no-legend 2>/dev/null | grep -q .; then
            run_root systemctl enable --now "$svc" || warn "Could not start ${svc} right now (enabled for boot)."
        else
            info "Unit ${svc} not installed; skipping."
        fi
    done
fi
ok "Input group, uinput, udev rules, and hardware services provisioned."

# =============================================================================
# 5. GREETD & RETICLE GREETER DEPLOYMENT
# =============================================================================
step_hdr "5/8" "Deploying greetd & Reticle Greeter"

if [[ "$SKIP_GREETER" -eq 1 ]]; then
    info "Skipped greetd & Reticle Greeter deployment (--skip-greeter)."
else
    GREETER_SRC="${REPO_ROOT}/quickshell/reticle-greeter"
    GREETER_DST="/usr/share/reticle-greeter"

    if [[ "$DRY_RUN" -eq 1 ]]; then
        info "[DRY-RUN] Sync ${GREETER_SRC} -> ${GREETER_DST} (0755 dirs, 0644 files, 0755 scripts)"
    else
        run_root install -d -m 0755 "$GREETER_DST"
        while IFS= read -r -d '' src_file; do
            rel="${src_file#"${GREETER_SRC}/"}"
            dst_file="${GREETER_DST}/${rel}"
            dst_dir="$(dirname -- "$dst_file")"
            run_root install -d -m 0755 "$dst_dir"
            mode="0644"
            case "$rel" in
                scripts/*.py|scripts/*.sh) mode="0755" ;;
            esac
            run_root install -m "$mode" "$src_file" "$dst_file"
        done < <(find "$GREETER_SRC" -type f ! -path '*/__pycache__/*' ! -name '*.pyc' -print0)
    fi

    run_root install -Dm644 "${REPO_ROOT}/assets/greetd/config.toml" /etc/greetd/config.toml
    run_root install -Dm644 "${REPO_ROOT}/assets/greetd/hyprland-greeter.conf" /etc/greetd/hyprland-greeter.conf
    run_root install -Dm644 "${REPO_ROOT}/assets/greetd/environments" /etc/greetd/environments
    run_root install -Dm644 "${REPO_ROOT}/assets/tmpfiles/reticle-greeter.conf" /etc/tmpfiles.d/reticle-greeter.conf

    if command -v systemd-tmpfiles >/dev/null 2>&1; then
        run_root systemd-tmpfiles --create /etc/tmpfiles.d/reticle-greeter.conf
    fi

    if [[ -x "${REPO_ROOT}/scripts/reticle-greeter-sync" ]]; then
        run_root env "RETICLE_SOURCE_HOME=${TARGET_HOME}" python3 "${REPO_ROOT}/scripts/reticle-greeter-sync" --system-seed || true
    fi

    # Verify greeter user read permissions BEFORE enabling greetd
    if [[ "$DRY_RUN" -eq 1 ]]; then
        info "[DRY-RUN] Verify greeter user read access to /usr/share/reticle-greeter/shell.qml and /etc/greetd/hyprland-greeter.conf"
    elif id greeter >/dev/null 2>&1; then
        if ! run_root su -s /bin/sh greeter -c 'test -r /usr/share/reticle-greeter/shell.qml && test -r /etc/greetd/hyprland-greeter.conf'; then
            err "User 'greeter' cannot read /usr/share/reticle-greeter/shell.qml or /etc/greetd/hyprland-greeter.conf! Aborting before enabling greetd."
            exit 1
        fi
        ok "Verified 'greeter' user read permissions on reticle-greeter & hyprland-greeter.conf."
    else
        warn "System user 'greeter' not found (is greetd installed?); skipping greeter read test."
    fi

    if command -v systemctl >/dev/null 2>&1; then
        for old_dm in sddm.service gdm.service lightdm.service ly.service plasmalogin.service; do
            if systemctl is-enabled "$old_dm" >/dev/null 2>&1; then
                info "Disabling conflicting display manager: ${old_dm}"
                run_root systemctl disable "$old_dm" || true
            fi
        done
        if systemctl list-unit-files greetd.service --no-legend 2>/dev/null | grep -q .; then
            run_root systemctl enable --force greetd.service
            ok "Enabled greetd.service."
        else
            warn "greetd.service unit not found; install greetd to enable graphical login."
        fi
    fi
fi

# =============================================================================
# 6. USER CONFIG SYNC, NATIVE HELPER BUILD & THEME BOOTSTRAP (AS TARGET_USER)
# =============================================================================
step_hdr "6/8" "Syncing user configs, building OSK helper & bootstrapping dark theme (as ${TARGET_USER})"

SYNC_ARGS=(--install)
if [[ -z "${WAYLAND_DISPLAY:-}" || -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    SYNC_ARGS+=(--no-reload)
fi
run_user python3 "${REPO_ROOT}/scripts/reticle-sync-configs" "${SYNC_ARGS[@]}"

# Ensure clean ownership on all user-managed Reticle directories & symlinks
OWN_TARGETS=(
    "${TARGET_HOME}/.config/reticle"
    "${TARGET_HOME}/.config/hypr"
    "${TARGET_HOME}/.config/qt6ct"
    "${TARGET_HOME}/.config/gtk-3.0"
    "${TARGET_HOME}/.config/gtk-4.0"
    "${TARGET_HOME}/.config/quickshell"
    "${TARGET_HOME}/.local/share/color-schemes"
)
for p in "${OWN_TARGETS[@]}"; do
    if [[ "$DRY_RUN" -eq 1 ]]; then
        info "[DRY-RUN] Ensure ownership ${TARGET_USER}:${TARGET_GROUP} on ${p}"
    elif [[ -e "$p" || -L "$p" ]]; then
        run_root chown -hR "${TARGET_USER}:${TARGET_GROUP}" "$p"
    fi
done
if [[ "$DRY_RUN" -eq 0 ]]; then
    shopt -s nullglob
    reticle_bins=("${TARGET_HOME}/.local/bin"/reticle-*)
    shopt -u nullglob
    if [[ ${#reticle_bins[@]} -gt 0 ]]; then
        run_root chown -h "${TARGET_USER}:${TARGET_GROUP}" "${reticle_bins[@]}"
    fi
fi

# Bootstrap theme engine (writes theme.json, kdeglobals, dolphinrc, qt6ct, GTK3/4, reticle-theme-colors.lua)
THEME_SCRIPT="${REPO_ROOT}/quickshell/reticle/scripts/theme_apply.py"
if [[ -f "$THEME_SCRIPT" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        run_user python3 "$THEME_SCRIPT" --mode dark
    else
        run_user python3 "$THEME_SCRIPT" --mode dark >/dev/null
        ok "Theme engine bootstrapped (--mode dark)."
    fi
fi

# Mark first-login graphical bootstrap pending when installed from a bare TTY
if [[ -z "${WAYLAND_DISPLAY:-}" || -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    FIRST_LOGIN_FLAG="${TARGET_HOME}/.config/reticle/.first-login-pending"
    info "No active Hyprland session detected; scheduling first-login graphical bootstrap (${FIRST_LOGIN_FLAG})."
    run_user mkdir -p "${TARGET_HOME}/.config/reticle"
    run_user touch "$FIRST_LOGIN_FLAG"
else
    ok "Live Hyprland session active; graphical environment already synced."
fi

# =============================================================================
# 7. PACMAN POST-TRANSACTION UPGRADE HOOK
# =============================================================================
step_hdr "7/8" "Installing pacman post-transaction sync hook"

run_root install -Dm644 "${REPO_ROOT}/assets/pacman/99-reticle-sync.hook" /etc/pacman.d/hooks/99-reticle-sync.hook
run_root install -Dm755 "${REPO_ROOT}/scripts/reticle-pacman-hook" /usr/local/bin/reticle-pacman-hook
ok "Installed /etc/pacman.d/hooks/99-reticle-sync.hook and /usr/local/bin/reticle-pacman-hook."

# =============================================================================
# 8. AUTOMATIC END-OF-INSTALL DOCTOR CHECK
# =============================================================================
step_hdr "8/8" "Running reticle-doctor verification"

# Always run --post-install at the end of install.sh (even if WAYLAND_DISPLAY /
# HYPRLAND_INSTANCE_SIGNATURE are set from the pre-reboot desktop), since
# Reticle Shell & Reticle Greeter take over cleanly after reboot.
DOCTOR_MODE="--post-install"

if [[ "$NO_DOCTOR" -eq 1 ]]; then
    info "Skipped reticle-doctor (--no-doctor)."
else
    DOCTOR_SCRIPT="${REPO_ROOT}/scripts/reticle-doctor"
    if [[ -f "$DOCTOR_SCRIPT" ]]; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
            run_user python3 "$DOCTOR_SCRIPT" "$DOCTOR_MODE"
        else
            run_user python3 "$DOCTOR_SCRIPT" "$DOCTOR_MODE" || warn "reticle-doctor reported issues — review the feedback block above."
        fi
    else
        warn "scripts/reticle-doctor not found; skipping diagnostics."
    fi
fi

printf '\n%s============================================================%s\n' "$C_BOLD" "$C_RESET"
if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '%sReticle Shell dry-run complete — zero changes were made.%s\n' "$C_GREEN" "$C_RESET"
else
    printf '%sReticle Shell installation complete!%s\n' "$C_GREEN" "$C_RESET"
    printf 'Next step: %sreboot%s into Reticle Greeter -> Hyprland, then run %sreticle-doctor --live%s afterward.\n' "$C_BOLD" "$C_RESET" "$C_CYAN" "$C_RESET"
fi
printf '%s============================================================%s\n' "$C_BOLD" "$C_RESET"
