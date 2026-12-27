#!/bin/sh
# Connect the WireGuard profile "wg" when the default route leaves the home
# LAN 10.69.0.0/16, and drop it at home. Only a tunnel this script brought up
# is dropped at home: a manual connect is left alone (marker @state@).

IFACE=$1
ACTION=$2

# Ignore the tunnel's own events (they would recurse) and all but up/down.
[ "$IFACE" = wg ] && exit 0
case "$ACTION" in
  up | down) ;;
  *) exit 0 ;;
esac

# One run at a time; a later event re-checks after the run before it.
exec 9>@lock@
@flock@ -w 10 9 || exit 0

# Let routes settle after the event before deciding.
@sleep@ 2
routes=$(@ip@ -4 route show default 2>/dev/null) || routes=

if printf '%s\n' "$routes" | @grep@ -Eq '^default via 10\.69\.'; then
  if [ -e @state@ ]; then
    if @nmcli@ -t -f NAME connection show --active 2>/dev/null | @grep@ -Fxq wg; then
      @nmcli@ connection down wg >/dev/null 2>&1 ||
        printf 'wg-autoconnect: failed to down wg\n'
    fi
    @rm@ -f @state@
  fi
elif [ -n "$routes" ]; then
  if ! @nmcli@ -t -f NAME connection show --active 2>/dev/null | @grep@ -Fxq wg; then
    if @timeout@ 20 @nmcli@ connection up wg >/dev/null 2>&1; then
      : >@state@
    else
      printf 'wg-autoconnect: failed to bring up wg\n'
    fi
  fi
fi
exit 0
