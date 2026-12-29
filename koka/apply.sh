#!/bin/sh
# Koka-слой для Zapret Manager.
#
# Делает две вещи:
#   1) полностью убирает отдельную веб-панель (uhttpd.zmweb на :7788,
#      /www/zm-webui.html, /www/zm/app.js, /www/zm/app.css);
#   2) подключает Koka-оформление LuCI-страниц (koka.css + @import).
#
# Скрипт идемпотентен: его можно запускать повторно после обновления
# Zapret Manager — он вернёт всё в нужное состояние.
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
DEST=/www/luci-static/resources/view/zapret-manager

# --- 1. Отдельная веб-панель: выключаем и удаляем -------------------------
if uci -q get uhttpd.zmweb >/dev/null 2>&1; then
	uci -q delete uhttpd.zmweb
	uci -q commit uhttpd
	RESTART_UHTTPD=1
fi

rm -f /www/zm-webui.html
rm -rf /www/zm-webui
rm -f /www/zm/app.js /www/zm/app.css

# Сохраняем /www/zm/look.json и theme.txt — их читают LuCI-страницы.

if [ "${RESTART_UHTTPD:-0}" = 1 ]; then
	/etc/init.d/uhttpd restart >/dev/null 2>&1 || true
fi

# --- 1b. Обновления панели — с нашего форка, а не с оригинала --------------
# После self-update из upstream в установленных файлах снова оказываются
# ссылки StressOzz/Zapret-Manager. Переводим их на форк: и ZM_SCRIPT_URL
# (по нему панель скачивает обновление), и обёртки zms/zmw, и LuCI-страницы.
ZM_DIR=/opt/zapret-manager-luci
if [ -d "$ZM_DIR" ]; then
	for f in $(grep -rl 'StressOzz/Zapret-Manager' "$ZM_DIR" 2>/dev/null); do
		sed -i 's#StressOzz/Zapret-Manager#moseszz007/Zapret-Manager#g' "$f"
	done
fi
for f in /usr/bin/zms /usr/bin/zmsA /usr/bin/zmw /usr/libexec/rpcd/zapret-manager; do
	[ -f "$f" ] && grep -q 'StressOzz/Zapret-Manager' "$f" 2>/dev/null &&
		sed -i 's#StressOzz/Zapret-Manager#moseszz007/Zapret-Manager#g' "$f"
done
# Страницы LuCI: ссылки на релизы (/releases/) не трогаем — в форке их нет.
for f in /www/luci-static/resources/view/zapret-manager/*.js; do
	[ -f "$f" ] && grep -q 'StressOzz/Zapret-Manager' "$f" 2>/dev/null || continue
	awk '!/\/releases\// { gsub(/StressOzz\/Zapret-Manager/, "moseszz007/Zapret-Manager") } { print }' \
		"$f" > "$f.koka.tmp" && mv -f "$f.koka.tmp" "$f"
done

# --- 2. Koka-оформление LuCI ---------------------------------------------
[ -f "$DIR/luci/zapret-koka.css" ] || {
	echo "Koka: не найден luci/zapret-koka.css" >&2
	exit 1
}

mkdir -p "$DEST"
cp -f "$DIR/luci/zapret-koka.css" "$DEST/koka.css"

# style.css менеджера подключается как обычный stylesheet, поэтому
# @import в его начале — самый надёжный способ добавить наш слой.
if ! grep -q 'koka\.css' "$DEST/style.css"; then
	if printf '@import url("koka.css");\n' | cat - "$DEST/style.css" > "$DEST/style.css.koka.tmp"; then
		mv -f "$DEST/style.css.koka.tmp" "$DEST/style.css"
	else
		rm -f "$DEST/style.css.koka.tmp"
		echo "Koka: не удалось подключить koka.css к style.css" >&2
	fi
fi

# Сбрасываем кэш менеджера и держим build.txt и ZM_BUILD в common.js
# синхронными. Если обновить только build.txt, cacheGuard в common.js
# видит рассинхрон и перезагружает страницу дважды при каждом открытии.
BT=/www/luci-static/resources/zapret-manager/build.txt
if [ -f "$BT" ]; then
	new="$(date +%s)"
	{ echo "$new"; tail -n +2 "$BT"; } > "$BT.koka.tmp" && mv -f "$BT.koka.tmp" "$BT"
	for f in /www/luci-static/resources/zapret-manager/common.js \
		/www/luci-static/resources/bytetube/common.js; do
		[ -f "$f" ] || continue
		sed -i \
			-e "s/__ZM_BUILD__/$new/g" \
			-e "s/var ZM_BUILD = '[0-9]*'/var ZM_BUILD = '$new'/" \
			-e "s/test('[0-9]*') ? '?v=[0-9]*'/test('$new') ? '?v=$new'/" \
			"$f"
	done
fi

rm -f /tmp/luci-indexcache.*
rm -rf /tmp/luci-modulecache

# --- 3. WRT Remote: подбор и тест стратегий Zapret2 в панели -----------------
if [ -f "$DIR/z2-tools/install.sh" ]; then
	sh "$DIR/z2-tools/install.sh" || echo "Koka: z2-tools завершились с ошибкой" >&2
fi

# --- 4. Zapret2 после перезагрузки (PPPoE): ждать WAN, hotplug reload_ifsets ---
if [ -f "$DIR/z2-tools/zapret2-bootfix.sh" ]; then
	sh "$DIR/z2-tools/zapret2-bootfix.sh" || echo "Koka: zapret2-bootfix завершился с ошибкой" >&2
fi

# --- 5. DNS Proxy на AdGuard dnsproxy вместо https-dns-proxy ----------------
if [ -f "$DIR/doh/patch-doh.sh" ]; then
	sh "$DIR/doh/patch-doh.sh" "$DEST" || echo "Koka: DoH-патч завершился с ошибкой" >&2
fi

echo "Koka: Zapret Manager переведён в LuCI-режим, веб-панель удалена."
