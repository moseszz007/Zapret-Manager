#!/bin/sh
# Koka-сторож для Zapret Manager.
#
# Панель умеет сама обновляться: скачивает ZapretManager_LuCI.sh с GitHub и
# запускает его. Обновление перезаписывает backend.sh, mod/*.sh, rpcd-скрипт
# и LuCI-страницы — наши правки (Koka-слой, карточки Zapret2, ссылки на форк)
# при этом пропадают. Сторож запускается из cron каждые 5 минут, замечает
# подмену backend.sh и заново применяет /root/koka/apply.sh.
#
# Скрипт ничего не делает, если всё на месте: сравнение по md5 backend.sh
# плюс быстрые проверки маркеров наших правок.

KOKA=/root/koka
APPLY="$KOKA/apply.sh"
MARK="$KOKA/.applied"
B=/opt/zapret-manager-luci/backend.sh

[ -x "$APPLY" ] || exit 0
[ -f "$B" ] || exit 0

# Не мешаем идущему обновлению панели и параллельному запуску apply.sh.
[ -f /tmp/zm_update_install.sh ] && exit 0
[ -d /tmp/koka-apply.lock ] && exit 0

sig="$(md5sum "$B" 2>/dev/null | awk '{print $1}')"
[ -n "$sig" ] || exit 0

need=0
old=""
[ -f "$MARK" ] && read -r old < "$MARK"
[ "$sig" = "$old" ] || need=1
# Наши правки в backend.sh и mod/zapret.sh.
grep -q 'z2t_' "$B" 2>/dev/null || need=1
grep -q 'z2t_' /opt/zapret-manager-luci/mod/zapret.sh 2>/dev/null || need=1
# Ссылки обновления должны вести на форк.
# Koka: DNS Proxy на AdGuard dnsproxy (модуль doh, правки backend, страница).
grep -q 'KOKA_DOH_MOD_BEGIN' /opt/zapret-manager-luci/mod/doh.sh 2>/dev/null || need=1
grep -q 'KOKA_DOH_BEGIN' "$B" 2>/dev/null || need=1
grep -q 'StressOzz/Zapret-Manager' "$B" 2>/dev/null && need=1

[ "$need" = 1 ] || exit 0

mkdir /tmp/koka-apply.lock 2>/dev/null || exit 0
trap 'rmdir /tmp/koka-apply.lock 2>/dev/null' EXIT

logger -t koka "Zapret Manager обновился — возвращаю Koka-слой"
sh "$APPLY" >/tmp/koka-apply.log 2>&1

sig2="$(md5sum "$B" 2>/dev/null | awk '{print $1}')"
[ -n "$sig2" ] && echo "$sig2" > "$MARK"
exit 0
