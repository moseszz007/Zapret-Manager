#!/bin/sh
# Koka-слой для Zapret Manager из форка moseszz007/Zapret-Manager.
#
# Скачивает файлы слоя и запускает koka/install.sh:
#   · только LuCI — отдельная веб-панель (порт 7788) выключается;
#   · оформление Koka под LuCI-страницы панели;
#   · карточки «Подбор» и «Тест» стратегий Zapret2;
#   · автофикс запуска Zapret2 после перезагрузки роутера (PPPoE/WAN);
#   · cron-сторож, возвращающий слой после самообновления панели.
#
# Идемпотентно, можно запускать повторно:
#   sh koka/bootstrap.sh
#
# Если GitHub не открывается напрямую — пробуются jsdelivr, gh-proxy.org и
# ghfast.top. Если сеть недоступна, но слой уже лежит в /root/koka —
# применяется он.

REPO="moseszz007/Zapret-Manager"
BRANCH="main"
D=/tmp/koka-layer-src
RAW="https://raw.githubusercontent.com/$REPO/$BRANCH/koka"
JSD="https://cdn.jsdelivr.net/gh/$REPO@$BRANCH/koka"
GHP="https://gh-proxy.org/https://raw.githubusercontent.com/$REPO/$BRANCH/koka"
GHF="https://ghfast.top/https://raw.githubusercontent.com/$REPO/$BRANCH/koka"
FILES="
apply.sh
guard.sh
install.sh
luci/zapret-koka.css
z2-tools/install.sh
z2-tools/z2f-mod.sh
z2-tools/z2f-rpc.js
z2-tools/z2f-card.js
z2-tools/z2t-mod.sh
z2-tools/z2t-rpc.js
z2-tools/z2t-card.js
z2-tools/z2t-worker.sh
z2-tools/fs2t-mod.sh
z2-tools/fs2t-rpc.js
z2-tools/fs2t-card.js
z2-tools/fs2t-worker.sh
z2-tools/z2-bootfix.sh
z2-tools/zapret2-bootfix.sh
doh/patch-doh.sh
doh/mod-override.sh
doh/backend-override.sh
doh/dnsproxy.conf
doh/doh.js
"

fetch() {   # <url> <out>
	if command -v curl >/dev/null 2>&1; then
		curl -fsSL --connect-timeout 8 --max-time 60 -A koka-layer -o "$2" "$1" 2>/dev/null && return 0
	fi
	if command -v wget >/dev/null 2>&1; then
		wget -q -T 60 -O "$2" "$1" 2>/dev/null && return 0
	fi
	if command -v uclient-fetch >/dev/null 2>&1; then
		uclient-fetch -q -T 60 -O "$2" "$1" 2>/dev/null && return 0
	fi
	return 1
}

get_layer() {
	rm -rf "$D"
	mkdir -p "$D/koka/luci" "$D/koka/z2-tools" "$D/koka/doh" || return 1
	for rel in $FILES; do
		ok=0
		for u in "$RAW/$rel" "$JSD/$rel" "$GHP/$rel" "$GHF/$rel"; do
			rm -f "$D/koka/$rel"
			fetch "$u" "$D/koka/$rel" || continue
			[ -s "$D/koka/$rel" ] || continue
			# Заглушки провайдера / HTML-страница «not found» вместо файла не подходят.
			if head -c 256 "$D/koka/$rel" 2>/dev/null | grep -qiE '<!doctype|<html'; then
				rm -f "$D/koka/$rel"
				continue
			fi
			case "$rel" in
				*.sh) sh -n "$D/koka/$rel" 2>/dev/null || { rm -f "$D/koka/$rel"; continue; } ;;
			esac
			ok=1
			break
		done
		[ "$ok" = 1 ] || { echo "!! не скачался $rel" >&2; rm -rf "$D"; return 1; }
	done
	chmod 755 "$D/koka/"*.sh "$D/koka/z2-tools/"*.sh 2>/dev/null
	return 0
}

if get_layer; then
	sh "$D/koka/install.sh"
	rc=$?
	rm -rf "$D"
	if [ "$rc" = 0 ]; then
		echo "Koka-слой Zapret Manager применён"
		exit 0
	fi
	echo "!! koka/install.sh завершился с кодом $rc" >&2
	exit 1
fi

# Запасной вариант: слой уже лежал на роутере с прошлой установки.
if [ -x /root/koka/install.sh ]; then
	sh /root/koka/install.sh && echo "Koka-слой Zapret Manager применён (из /root/koka)" && exit 0
fi

echo "!! Koka-слой не применён: не скачались файлы и нет /root/koka/install.sh" >&2
exit 1
