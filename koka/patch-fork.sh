#!/bin/sh
# Koka-патч форка Zapret Manager (moseszz007/Zapret-Manager).
#
# Запускается после синхронизации с upstream (см. .github/workflows/sync-upstream.yml):
#   1) переводит ссылки установки/обновления с StressOzz/Zapret-Manager на форк
#      (ссылки на релизы /releases/ не трогаем — релизов в форке нет);
#   2) вшивает в конец установщика ZapretManager_LuCI.sh блок Koka-слоя:
#      после обычной установки на флеш он сам применяет koka/bootstrap.sh
#      (LuCI-режим, оформление, карточки Zapret2, автофикс запуска Zapret2,
#      cron-сторож). Поэтому установка одной командой из форка даёт не оригинал,
#      а Zapret Manager с изменениями Koka.
#
# Скрипт идемпотентен: повторный запуск ничего не дублирует.

set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# 1. Ссылки на форк в файлах upstream.
for f in readme.md readme_ssh.md Zapret-Manager.sh ZapretManager_LuCI.sh ZapretManager_Select.sh files/proxy_zms.sh files/Mixomo/mixomo_openwrt_install.sh; do
	[ -f "$f" ] || continue
	awk '!/\/releases\// { gsub(/StressOzz\/Zapret-Manager/, "moseszz007/Zapret-Manager") } { print }' "$f" > "$f.fork" && mv "$f.fork" "$f"
done

# 2. Koka-слой в установщике: блок в конце файла всегда перегенерируется из
#    koka/bootstrap.sh, поэтому правки слоя попадают в установщик при каждом sync.
#    Сначала убираем прежний блок (если был).
awk '
	/^# >>> KOKA_LAYER_BEGIN/ { skip = 1 }
	!skip { print }
	/^# <<< KOKA_LAYER_END/ { skip = 0 }
' ZapretManager_LuCI.sh > ZapretManager_LuCI.sh.koka-tmp && mv ZapretManager_LuCI.sh.koka-tmp ZapretManager_LuCI.sh

{
	printf '# >>> KOKA_LAYER_BEGIN (moseszz007/Zapret-Manager)\n'
	printf '# После обычной установки на флеш применяем Koka-слой (koka/bootstrap.sh):\n'
	printf '# LuCI-режим, оформление Koka, карточки Zapret2, автофикс запуска Zapret2, сторож.\n'
	printf 'if [ -z "${ZM_INST_MODE:-}" ] || [ "${ZM_INST_MODE:-}" = flash ]; then\n'
	printf '\t_koka_b=/tmp/koka-bootstrap.sh\n'
	printf '\tcat > "$_koka_b" <<'\''KOKA_BOOTSTRAP_EOF'\''\n'
	cat koka/bootstrap.sh
	printf 'KOKA_BOOTSTRAP_EOF\n'
	printf '\tif sh "$_koka_b" >/tmp/koka-setup.log 2>&1; then\n'
	printf '\t\techo -e "   ${GREEN}✓${NC} Koka-слой Zapret Manager применён: LuCI-режим, оформление, карточки Zapret2, автофикс запуска"\n'
	printf '\telse\n'
	printf '\t\techo -e "   ${YELLOW}!${NC} Koka-слой не применился — лог: /tmp/koka-setup.log (повторить: sh /root/koka/install.sh)"\n'
	printf '\tfi\n'
	printf '\trm -f "$_koka_b"\n'
	printf 'fi\n'
	printf '# Web UI: Koka Zapret Manager\n'
	printf '# <<< KOKA_LAYER_END\n'
} >> ZapretManager_LuCI.sh
