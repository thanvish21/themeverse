#!/usr/bin/env bash
# preview.sh — see what a theme looks like in your terminal before installing
#
# usage:
#   ./preview.sh naruto            # preview one theme
#   ./preview.sh                   # random theme
#   ./preview.sh --list            # show all available themes
#
# just reads the hermes yaml and prints colored blocks. nothing fancy.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEMES="$HERE/themes/hermes"

# need python for yaml parsing. sorry.
if ! command -v python3 >/dev/null 2>&1; then
    echo "need python3 for this, sorry" >&2
    exit 1
fi

list_themes() {
    echo "available themes:"
    echo ""
    for f in "$THEMES"/*.yaml; do
        name="$(basename "$f" .yaml)"
        # grab description from the yaml
        desc=$(python3 -c "
import yaml, sys
with open('$f') as fh:
    d = yaml.safe_load(fh)
print(d.get('description', 'no description')[:60])
" 2>/dev/null || echo "...")
        printf "  \033[1;36m%-28s\033[0m %s\n" "$name" "$desc"
    done
    echo ""
    echo "total: $(ls "$THEMES"/*.yaml 2>/dev/null | wc -l) themes"
}

random_theme() {
    # pick a random one
    local count=$(ls "$THEMES"/*.yaml 2>/dev/null | wc -l)
    local pick=$((RANDOM % count + 1))
    local file=$(ls "$THEMES"/*.yaml 2>/dev/null | sed -n "${pick}p")
    basename "$file" .yaml
}

preview() {
    local slug="$1"
    local file="$THEMES/$slug.yaml"

    if [ ! -f "$file" ]; then
        echo "theme '$slug' not found. run ./preview.sh --list to see what's available" >&2
        exit 1
    fi

    # extract everything we need in one python call
    eval "$(python3 -c "
import yaml, sys

with open('$file') as f:
    skin = yaml.safe_load(f)

c = skin['colors']
name = skin['name'].replace('-', ' ').title()
desc = skin.get('description', '')
agent = skin['branding'].get('agent_name', 'Agent')
welcome = skin['branding'].get('welcome', '')

# dump as shell variables
print(f'THEME_NAME=\"{name}\"')
print(f'THEME_DESC=\"{desc}\"')
print(f'THEME_AGENT=\"{agent}\"')
print(f'THEME_WELCOME=\"{welcome}\"')

# the important colors
for key in ['banner_border', 'banner_accent', 'banner_text', 'banner_dim',
            'ui_accent', 'prompt', 'ui_ok', 'ui_error', 'status_bar_bg',
            'status_bar_text', 'status_bar_strong']:
    val = c.get(key, '#888888')
    print(f'C_{key}=\"{val}\"')
")"

    echo ""
    echo "┌────────────────────────────────────────────────────────────────────┐"
    printf "│  \033[1m%-62s\033[0m│\n" "$THEME_NAME"
    printf "│  \033[2m%-62s\033[0m│\n" "$THEME_DESC"
    echo "├────────────────────────────────────────────────────────────────────┤"
    echo "│                                                                    │"
    echo "│  color palette:                                                    │"
    echo "│                                                                    │"

    # show color blocks
    printf "│    border   "
    printf "\033[48;2;$(hex_to_rgb "$C_banner_border")m      \033[0m  "
    printf "accent  "
    printf "\033[48;2;$(hex_to_rgb "$C_banner_accent")m      \033[0m  "
    printf "text    "
    printf "\033[48;2;$(hex_to_rgb "$C_banner_text")m      \033[0m"
    printf "   │\n"

    printf "│    accent   "
    printf "\033[48;2;$(hex_to_rgb "$C_ui_accent")m      \033[0m  "
    printf "ok      "
    printf "\033[48;2;$(hex_to_rgb "$C_ui_ok")m      \033[0m  "
    printf "error   "
    printf "\033[48;2;$(hex_to_rgb "$C_ui_error")m      \033[0m"
    printf "   │\n"

    printf "│    bar bg   "
    printf "\033[48;2;$(hex_to_rgb "$C_status_bar_bg")m      \033[0m  "
    printf "bar txt "
    printf "\033[48;2;$(hex_to_rgb "$C_status_bar_text")m      \033[0m  "
    printf "bar hi  "
    printf "\033[48;2;$(hex_to_rgb "$C_status_bar_strong")m      \033[0m"
    printf "   │\n"

    echo "│                                                                    │"
    echo "│  simulated terminal:                                               │"
    echo "│                                                                    │"

    # simulate a mini terminal with the theme colors
    printf "│  "
    printf "\033[48;2;$(hex_to_rgb "$C_status_bar_bg")m"
    printf "\033[38;2;$(hex_to_rgb "$C_status_bar_text")m"
    printf " %s " "$THEME_AGENT"
    printf "\033[0m"
    printf "                                                                  │\n"

    printf "│  "
    printf "\033[38;2;$(hex_to_rgb "$C_banner_accent")m"
    printf "%s" "$THEME_WELCOME"
    printf "\033[0m"
    # pad to edge
    local welcome_len=${#THEME_WELCOME}
    local pad=$((63 - welcome_len))
    printf "%${pad}s│\n"

    echo "│                                                                    │"
    printf "│  "
    printf "\033[38;2;$(hex_to_rgb "$C_prompt")m❯ \033[0m"
    printf "\033[38;2;$(hex_to_rgb "$C_banner_text")mhello world\033[0m"
    printf "                                                        │\n"

    printf "│  "
    printf "\033[38;2;$(hex_to_rgb "$C_ui_ok")m✓ \033[0m"
    printf "\033[38;2;$(hex_to_rgb "$C_banner_text")mtask completed successfully\033[0m"
    printf "                                          │\n"

    printf "│  "
    printf "\033[38;2;$(hex_to_rgb "$C_ui_error")m✗ \033[0m"
    printf "\033[38;2;$(hex_to_rgb "$C_banner_text")msomething went wrong\033[0m"
    printf "                                                  │\n"

    echo "│                                                                    │"
    echo "└────────────────────────────────────────────────────────────────────┘"
    echo ""
    echo "install: ./install.sh $slug"
    echo ""
}

# convert hex to r;g;b for truecolor
hex_to_rgb() {
    local hex="${1#\#}"
    local r=$((16#${hex:0:2}))
    local g=$((16#${hex:2:2}))
    local b=$((16#${hex:4:2}))
    echo "${r};${g};${b}"
}

compare() {
    local a="$1" b="$2"
    echo ""
    echo "comparing: $a vs $b"
    echo ""
    # just run both previews back to back, simpler than trying
    # to do side-by-side in a terminal
    preview "$a"
    preview "$b"
}

# main
case "${1:-}" in
    --list|-l)
        list_themes
        ;;
    --compare|-c)
        if [ -z "${2:-}" ] || [ -z "${3:-}" ]; then
            echo "usage: ./preview.sh --compare theme1 theme2" >&2
            exit 1
        fi
        compare "$2" "$3"
        ;;
    --help|-h)
        echo "usage: ./preview.sh [theme-name]"
        echo "       ./preview.sh --compare theme1 theme2"
        echo "  no args = random theme"
        echo "  --list  = list all themes"
        ;;
    "")
        slug=$(random_theme)
        echo "picking random theme: $slug"
        preview "$slug"
        ;;
    *)
        preview "$1"
        ;;
esac
