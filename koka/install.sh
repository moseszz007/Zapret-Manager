#!/bin/sh
# Установка Koka-слоя для Zapret Manager на роутер.
#
# 1) копирует слой в /root/koka (переживает обновления панели и перезагрузку);
# 2) применяет его (apply.sh): LuCI-режим, Koka-тема, карточки Zapret2,
#    ссылки обновления на форк moseszz007/Zapret-Manager;
# 3) ставит cron-сторожа, который заново применяет слой после каждого
#    самообновления панели (оно перезаписывает backend.sh и mod/*.sh).
#
# Запуск (из каталога koka в репозитории или из /root/koka):
#   sh koka/install.sh
set -e

SRC="$(cd "$(dirname "$0")" && pwd)"
DST=/root/koka

if [ "$SRC" != "$DST" ]; then
	mkdir -p "$DST"
	cp -f "$SRC/apply.sh" "$SRC/guard.sh" "$SRC/install.sh" "$DST/"
	rm -rf "$DST/luci" "$DST/z2-tools" "$DST/doh"
	cp -R "$SRC/luci" "$DST/luci"
	cp -R "$SRC/z2-tools" "$DST/z2-tools"
	cp -R "$SRC/doh" "$DST/doh"
fi
chmod 755 "$DST/apply.sh" "$DST/guard.sh" "$DST/install.sh"

sh "$DST/apply.sh"

# Сторож: cron каждые 5 минут. Строка помечена # koka-zm-guard, поэтому
# повторная установка не плодит дубликаты, а обновления панели её не трогают.
mkdir -p /etc/crontabs
LINE='*/5 * * * * sh /root/koka/guard.sh >/dev/null 2>&1 # koka-zm-guard'
if ! grep -qF '# koka-zm-guard' /etc/crontabs/root 2>/dev/null; then
	echo "$LINE" >> /etc/crontabs/root
fi
/etc/init.d/cron enable >/dev/null 2>&1 || true
/etc/init.d/cron restart >/dev/null 2>&1 || true

sig="$(md5sum /opt/zapret-manager-luci/backend.sh 2>/dev/null | awk '{print $1}')"
[ -n "$sig" ] && echo "$sig" > "$DST/.applied"

echo "Koka: слой установлен в $DST, сторож в cron каждые 5 минут"
