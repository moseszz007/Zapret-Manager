#!/bin/sh
# Koka overlay for Zapret Manager.
# 1) strips the standalone web panel (uhttpd zmweb + /www/zm web app);
# 2) installs the Koka LuCI views and styles over the upstream ones.
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"

# --- 1. Standalone web UI: off and gone ---
if uci -q get uhttpd.zmweb >/dev/null 2>&1; then
	uci -q delete uhttpd.zmweb
	uci -q commit uhttpd
fi
rm -f /www/zm-webui.html
rm -f /www/zm/app.js /www/zm/app.css
rm -rf /www/zm-webui

# --- 2. Koka LuCI layer ---
V=/www/luci-static/resources/view/zapret-manager
[ -d "$DIR/luci/view/zapret-manager" ] || { echo "Koka: luci view not found" >&2; exit 1; }
mkdir -p "$V"
cp -a "$DIR/luci/view/zapret-manager/." "$V/"
[ -f "$DIR/luci/style.css" ] && cp -f "$DIR/luci/style.css" "$V/style.css"

rm -f /tmp/luci-indexcache.*
rm -rf /tmp/luci-modulecache
[ -x /etc/init.d/rpcd ] && /etc/init.d/rpcd reload >/dev/null 2>&1 || true
[ -x /etc/init.d/uhttpd ] && /etc/init.d/uhttpd restart >/dev/null 2>&1 || true

echo "Koka: Zapret Manager LuCI layer applied, web panel removed."
