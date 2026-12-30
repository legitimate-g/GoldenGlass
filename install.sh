#!/usr/bin/env bash
set -Eeuo pipefail

THEME_NAME="GoldenGlass"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
THEME_DIR="${HOME}/.themes/${THEME_NAME}"
GTK4_CONFIG_DIR="${HOME}/.config/gtk-4.0"
GTK4_SOURCE_DIR="${SCRIPT_DIR}/gtk-4.0"
EXPO_UUID="RoundedExpo@legit"
EXPO_SOURCE_DIR="${SCRIPT_DIR}/${EXPO_UUID}"
EXPO_DIR="${HOME}/.local/share/cinnamon/extensions/${EXPO_UUID}"

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

on_error() {
    local status=$?
    printf '\nInstallation failed (command exit status %s).\n' "$status" >&2
    printf 'The theme may have been partially copied; rerun the installer after fixing the reported issue.\n' >&2
    exit "$status"
}
trap on_error ERR

usage() {
    printf 'Usage: bash install.sh [--rounded-expo | --no-rounded-expo]\n'
    printf '  --rounded-expo      Also install the optional Rounded Expo extension\n'
    printf '  --no-rounded-expo   Install only the theme, without asking\n'
}

install_expo=ask
for arg in "$@"; do
    case "$arg" in
        --rounded-expo) install_expo=yes ;;
        --no-rounded-expo) install_expo=no ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; fail "Unknown option: ${arg}" ;;
    esac
done

# Validate the repository layout before changing anything.
[[ -f "${SCRIPT_DIR}/index.theme" ]] || fail "index.theme was not found. Run this script from the GoldenGlass repository or extracted theme directory."
[[ -f "${SCRIPT_DIR}/cinnamon/cinnamon.css" ]] || fail "cinnamon/cinnamon.css is missing."
[[ -f "${SCRIPT_DIR}/gtk-3.0/gtk.css" ]] || fail "gtk-3.0/gtk.css is missing."
[[ -f "${GTK4_SOURCE_DIR}/gtk.css" ]] || fail "gtk-4.0/gtk.css is missing; GTK4 files cannot be installed."

THEME_COMPONENTS=(cinnamon gtk-2.0 gtk-3.0 gtk-4.0 metacity-1 xfwm4)
for component in "${THEME_COMPONENTS[@]}"; do
    [[ -d "${SCRIPT_DIR}/${component}" ]] || fail "Required theme directory '${component}/' is missing."
done

printf 'Installing %s...\n' "$THEME_NAME"

# Install the complete theme directory structure for Cinnamon, GTK2/3/4,
# and supported window-decoration themes.
mkdir -p -- "$THEME_DIR"
for component in "${THEME_COMPONENTS[@]}"; do
    cp -a -- "${SCRIPT_DIR}/${component}" "$THEME_DIR/"
done
cp -a -- "${SCRIPT_DIR}/index.theme" "$THEME_DIR/"
for file in metadata.json LICENSE; do
    if [[ -f "${SCRIPT_DIR}/${file}" ]]; then
        cp -a -- "${SCRIPT_DIR}/${file}" "$THEME_DIR/"
    fi
done

# GTK4/Libadwaita also reads user CSS from ~/.config/gtk-4.0.
# Copy the stylesheet and its relative assets into that directory.
mkdir -p -- "$GTK4_CONFIG_DIR"
if [[ -f "${GTK4_CONFIG_DIR}/gtk.css" ]] && ! cmp -s -- "${GTK4_SOURCE_DIR}/gtk.css" "${GTK4_CONFIG_DIR}/gtk.css"; then
    backup="${GTK4_CONFIG_DIR}/gtk.css.golden-glass-backup-$(date +%Y%m%d-%H%M%S)-$$"
    cp -a -- "${GTK4_CONFIG_DIR}/gtk.css" "$backup"
    printf 'Existing GTK4 stylesheet backed up to:\n  %s\n' "$backup"
fi
cp -a -- "${GTK4_SOURCE_DIR}/." "$GTK4_CONFIG_DIR/"

# Optional: a theme can't clip the workspaces to their rounded frames, but this
# extension can. It runs code inside Cinnamon, so only install it when asked to.
enable_expo() {
    local current updated
    command -v gsettings >/dev/null || return 1
    current="$(gsettings get org.cinnamon enabled-extensions 2>/dev/null)" || return 1
    case "$current" in
        *"'${EXPO_UUID}'"*) return 0 ;;
        "@as []"|"[]") updated="['${EXPO_UUID}']" ;;
        "["*"]") updated="${current%]}, '${EXPO_UUID}']" ;;
        *) return 1 ;;
    esac
    gsettings set org.cinnamon enabled-extensions "$updated"
}

if [[ "$install_expo" == ask ]]; then
    install_expo=no
    if [[ -t 0 && -f "${EXPO_SOURCE_DIR}/extension.js" ]]; then
        printf '\nIn the workspace switcher (Expo), workspace corners stick out past their rounded frames.\n'
        printf 'The optional Rounded Expo extension fixes this (made for Cinnamon 6.6).\n'
        read -r -p 'Install and enable it? [y/N] ' reply || reply=""
        if [[ "$reply" =~ ^[Yy]([Ee][Ss])?$ ]]; then
            install_expo=yes
        fi
    fi
fi

if [[ "$install_expo" == yes ]]; then
    for file in extension.js metadata.json icon.png; do
        [[ -f "${EXPO_SOURCE_DIR}/${file}" ]] || fail "The theme was installed, but ${EXPO_UUID}/${file} is missing."
    done
    mkdir -p -- "$EXPO_DIR"
    cp -a -- "${EXPO_SOURCE_DIR}/." "$EXPO_DIR/"
    printf '\nRounded Expo installed to:\n  %s\n' "$EXPO_DIR"
    if enable_expo; then
        printf 'Rounded Expo is enabled. You can turn it off in System Settings > Extensions.\n'
    else
        printf 'Enable it in System Settings > Extensions.\n'
    fi
fi

printf '\n%s installed successfully.\n' "$THEME_NAME"
printf 'Theme files: %s\n' "$THEME_DIR"
printf 'GTK4 overrides: %s\n' "$GTK4_CONFIG_DIR"
printf '\nNext: open System Settings > Themes and select %s under Desktop and Applications.\n' "$THEME_NAME"
printf 'For the intended appearance, optionally install Blur Cinnamon and Rounded Corners.\n'
printf 'If GTK4 applications were already open, close and reopen them to reload the stylesheet.\n'
