#!/usr/bin/env bash
# Waybar indicator: shows an icon when ~/nix-config HEAD is behind origin/main.
set -uo pipefail

cfg="${NIX_CONFIG:-$HOME/nix-config}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/nixupd"
cache="$state/check"
ttl=1800

show_update() {
    echo '{"text": "󰚰", "tooltip": "nix-config update available on origin/main\nClick to update", "class": "stale"}'
}

show_fresh() {
    echo '{"text": "", "class": "fresh"}'
}

now=$(date +%s)
head=$(git -C "$cfg" rev-parse HEAD 2>/dev/null || true)

if [[ -r $cache ]]; then
    read -r ts cached_head status <"$cache" || true
    if [[ ${ts:-} =~ ^[0-9]+$ && ${status:-} =~ ^[01]$ && ${cached_head:-} == "$head" ]] &&
        ((now - ts < ttl)); then
        if ((status)); then show_update; else show_fresh; fi
        exit 0
    fi
fi

status=0
# Keep the check cheap and bounded: a failed or slow fetch means no update.
if GIT_TERMINAL_PROMPT=0 timeout 10 git -C "$cfg" fetch --quiet --no-tags origin \
    +refs/heads/main:refs/remotes/origin/main 2>/dev/null; then
    ahead=$(git -C "$cfg" rev-list --count HEAD..origin/main 2>/dev/null || true)
    if [[ ${ahead:-} =~ ^[0-9]+$ ]] && ((ahead > 0)); then
        status=1
    fi
fi

mkdir -p "$state" 2>/dev/null || true
printf '%s %s %s\n' "$now" "$head" "$status" >"$cache" 2>/dev/null || true

if ((status)); then show_update; else show_fresh; fi
