#!/bin/sh
# Koka: DNS Proxy на AdGuard dnsproxy вместо https-dns-proxy.
# Идемпотентно вшивает модуль, страницу и правки backend в установленный Zapret Manager.
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
DEST="${1:-/www/luci-static/resources/view/zapret-manager}"
ZM="/opt/zapret-manager-luci"
B="$ZM/backend.sh"
M="$ZM/mod/doh.sh"

strip_block() {   # <файл> <начальный маркер> <конечный маркер>
	awk -v b="$2" -v e="$3" '
		$0 == b { skip = 1; next }
		$0 == e { skip = 0; next }
		!skip { print }
	' "$1"
}

mkdir -p "$ZM/doh" "$DEST"
cp -f "$DIR/dnsproxy.conf" "$ZM/doh/dnsproxy.conf"
cp -f "$DIR/doh.js" "$DEST/doh.js"
chmod 644 "$DEST/doh.js" "$ZM/doh/dnsproxy.conf"

# 1. mod/doh.sh: старые общие функции остаются, наши действия дописываются в конец.
if [ -f "$M" ]; then
	strip_block "$M" '# >>> KOKA_DOH_MOD_BEGIN' '# <<< KOKA_DOH_MOD_END' > "$M.koka-tmp"
	{
		cat "$M.koka-tmp"
		printf '\n# >>> KOKA_DOH_MOD_BEGIN\n'
		sed '/^# >>> KOKA_DOH_MOD_BEGIN$/d; /^# <<< KOKA_DOH_MOD_END$/d' "$DIR/mod-override.sh"
		printf '# <<< KOKA_DOH_MOD_END\n'
	} > "$M.koka-new"
	mv -f "$M.koka-new" "$M"
	chmod 644 "$M"
	rm -f "$M.koka-tmp"
fi

# 2. backend.sh: упоминания пакета https-dns-proxy переводим на dnsproxy
#    (health, проверки конфликтов, SI_DOH_INIT), пункт меню — DNS Proxy (AdGuard),
#    и вставляем переопределения doh_status/_zo_doh_hosts перед запуском команды.
if [ -f "$B" ]; then
	strip_block "$B" '# >>> KOKA_DOH_BEGIN' '# <<< KOKA_DOH_END' > "$B.koka-doh1"
	sed -i 's#https-dns-proxy#dnsproxy#g' "$B.koka-doh1"
	sed -i 's/^doh|DNS over HTTPS|/doh|DNS Proxy (AdGuard)|/' "$B.koka-doh1"
	awk -v bf="$DIR/backend-override.sh" '
		/^if \[ -n "\$ZM_DEFER" \]; then/ && !done {
			print "# >>> KOKA_DOH_BEGIN"
			while ((getline l < bf) > 0) {
				if (l == "# >>> KOKA_DOH_BEGIN" || l == "# <<< KOKA_DOH_END") continue
				print l
			}
			close(bf)
			print "# <<< KOKA_DOH_END"
			done = 1
		}
		{ print }
	' "$B.koka-doh1" > "$B.koka-new"
	mv -f "$B.koka-new" "$B"
	chmod 755 "$B"
	rm -f "$B.koka-doh1"
fi

# 3. Подпись страницы в общем JS (только для пункта doh).
C="/www/luci-static/resources/zapret-manager/common.js"
if [ -f "$C" ]; then
	sed -i "s/return 'DNS over HTTPS';/return 'DNS Proxy';/" "$C" 2>/dev/null || true
fi

exit 0
