#!/bin/sh
# WRT Remote: тест стратегий Flowseal 2.0 (fs2t).
# Перебирает профили Flowseal 2.0 (fs2_list), применяет каждый,
# перезапускает zapret2, проверяет доступность сайтов (общий список + YouTube + Discord),
# сохраняет результат. Категорий нет — один общий прогон.

Z=/opt/zapret-manager-luci/state/fs2test
INIT=/etc/init.d/zapret2
LOG="$Z/log"
RES="$Z/results"
PRG="$Z/progress"
STOP="$Z/stop"
DONE="$Z/done"
TMP="$Z/tmp"
SUITE_URL="https://raw.githubusercontent.com/hyperion-cs/dpi-checkers/refs/heads/main/ru/tcp-16-20/suite.v2.json"
DISCORD_DOMAINS="discord.com discordapp.com discord.gg discord.media discordapp.net cdn.discordapp.com media.discordapp.net gateway.discord.gg images-ext-1.discordapp.net support.discord.com"
YT_DOMAINS="youtu.be youtube.com i.ytimg.com i9.ytimg.com yt3.ggpht.com yt4.ggpht.com googleapis.com jnn-pa.googleapis.com googleusercontent.com signaler-pa.youtube.com youtubei.googleapis.com manifest.googlevideo.com yt3.googleusercontent.com rr4---sn-q4flrnsl.googlevideo.com rr5---sn-n8v7knez.googlevideo.com rr2---sn-q4fl6ndl.googlevideo.com rr1---sn-q4fl6n6y.googlevideo.com rr1---sn-4axm-n8vs.googlevideo.com rr2---sn-hgn7ynek.googlevideo.com rr14---sn-n8v7kn7r.googlevideo.com rr16---sn-axq7sn76.googlevideo.com rr4---sn-jvhnu5g-c35d.googlevideo.com rr1---sn-8ph2xajvh-5xge.googlevideo.com rr1---sn-xguxaxjvh-gufl.googlevideo.com rr1---sn-gvnuxaxjvh-5gie.googlevideo.com rr1---sn-gvnuxaxjvh-o8ge.googlevideo.com rr5---sn-gvnuxaxjvh-n8vk.googlevideo.com rr10---sn-gvnuxaxjvh-304z.googlevideo.com rr12---sn-gvnuxaxjvh-bvwz.googlevideo.com rr1---sn-ug5onuxaxjvh-p3ul.googlevideo.com rr1---sn-ug5onuxaxjvh-n8v6.googlevideo.com rr1---sn-u5uuxaxjvhg0-ocje.googlevideo.com"

mkdir -p "$Z"
echo $$ > "$Z/run.pid"
rm -f "$DONE" "$STOP" "$Z/rc"
: > "$LOG"; : > "$RES"; : > "$PRG"; : > "$TMP.urls"

log() { printf '%s\n' "$*" >> "$LOG"; }

get_fs2_items() {
	# one path per line
	local j
	j="$(/opt/zapret-manager-luci/backend.sh fs2_list 2>/dev/null)" || j=""
	printf '%s' "$j" | tr '{},' '\n\n\n' | sed -n 's/.*"path": *"\([^"]*\)".*/\1/p'
}

build_urls() {
	: > "$TMP.urls"
	# Общие сайты (как zapret1/z2t all)
	cat >> "$TMP.urls" <<'EOF'
gosuslugi.ru|https://www.gosuslugi.ru
esia.gosuslugi.ru|https://esia.gosuslugi.ru
nalog.ru|https://nalog.ru
lkfl2.nalog.ru|https://lkfl2.nalog.ru
rutube.ru|https://rutube.ru
ntc.party|https://ntc.party/
instagram.com|https://instagram.com
facebook.com|https://facebook.com
rutracker.org|https://rutracker.org
nnmclub.to|https://nnmclub.to
rutor.info|https://rutor.info
openwrt.org|https://openwrt.org
x.com|https://x.com
forum.ru-board.com|https://forum.ru-board.com
play.google.com|https://play.google.com
downloads.openwrt.org|https://downloads.openwrt.org
EOF
	# YouTube + Discord (объединённо, без категорий)
	for d in $YT_DOMAINS; do printf '%s|https://%s/\n' "$d" "$d" >> "$TMP.urls"; done
	for d in $DISCORD_DOMAINS; do printf '%s|https://%s/\n' "$d" "$d" >> "$TMP.urls"; done
	# Доп. список из dpi-checkers (как в z2t)
	curl -fsSL --connect-timeout 6 --max-time 12 "$SUITE_URL" 2>/dev/null \
		| sed -n 's/.*"id":[[:space:]]*"\([^"]*\)".*"host":[[:space:]]*"\([^"]*\)".*/\1|\2/p' >> "$TMP.urls"
	awk -F'|' 'NF >= 2 && $2 != "" && !s[$2]++ { print }' "$TMP.urls" > "$TMP.urls2" && mv "$TMP.urls2" "$TMP.urls"
}

check_all() {
	local okf="$TMP.ok" run=0 total=0 ok=0 text link
	: > "$okf"
	while IFS='|' read -r text link; do
		[ -n "$link" ] || continue
		[ -f "$STOP" ] && break
		total=$((total + 1))
		(
			curl -sL --connect-timeout 4 --max-time 6 --speed-time 3 --speed-limit 1 --range 0-65535 \
				-A "Mozilla/5.0 (Windows NT 10.0; Win64; x64) curl/8.0" -o /dev/null -w '%{time_connect}' "$link" >/dev/null 2>&1 \
				&& echo 1 >> "$okf"
		) &
		run=$((run + 1))
		if [ "$run" -ge 8 ]; then
			wait
			run=0
			[ -f "$STOP" ] && break
		fi
	done < "$TMP.urls"
	wait
	ok="$(wc -l < "$okf" 2>/dev/null | tr -d ' ')"
	[ -n "$ok" ] || ok=0
	echo "$ok $total"
}

finish() {
	local raw
	raw="$RES.raw"
	if [ -s "$raw" ]; then
		awk -F'|' '{ printf "%d\t%s|%s|%s|%s\n", $2, $1, $2, $3, $4 }' "$raw" | sort -k1,1nr | cut -f2- > "$RES.s"
		mv -f "$RES.s" "$RES"
	fi
	rm -f "$raw" "$TMP.urls" "$TMP.urls2" "$TMP.ok" "$Z/candidates"
	echo "$1" > "$Z/rc"
	touch "$DONE"
	rm -f "$Z/run.pid"
}

RAW="$RES.raw"
: > "$RAW"

log "==> Подготовка списка сайтов для проверки (общие + YouTube + Discord, без категорий)"
build_urls
URLN="$(grep -c '|' "$TMP.urls" 2>/dev/null | tr -d ' ')"; [ -n "$URLN" ] || URLN=0
if [ "$URLN" = 0 ]; then log "!! Нет сайтов для проверки"; finish 2; exit 0; fi
log "==> Сайтов для проверки: $URLN"

get_fs2_items > "$Z/candidates"
TOTAL="$(grep -c . "$Z/candidates" 2>/dev/null | tr -d ' ')"; [ -n "$TOTAL" ] || TOTAL=0
if [ "$TOTAL" = 0 ]; then
	log "!! Не найдено стратегий Flowseal 2.0 (fs2_list пуст)"
	finish 2
	exit 0
fi
log "==> Найдено стратегий Flowseal 2.0: $TOTAL"

# Запоминаем текущую стратегию для восстановления
CUR_JSON="$(/opt/zapret-manager-luci/backend.sh fs2_list 2>/dev/null)"
CUR_NOW="$(printf '%s' "$CUR_JSON" | tr '{},' '\n\n\n' | sed -n 's/.*"now": *"\([^"]*\)".*/\1/p' | head -n 1)"
[ -n "$CUR_NOW" ] && printf '%s\n' "$CUR_NOW" > "$Z/original"

i=0
while IFS= read -r path; do
	[ -n "$path" ] || continue
	[ -f "$STOP" ] && break
	i=$((i + 1))
	name="$(basename "$path" .bat)"
	printf '%s|%s|%s\n' "$i" "$TOTAL" "$name" > "$PRG"
	log "[$i/$TOTAL] $name"
	ZM_FS2_SYNC=1 /opt/zapret-manager-luci/backend.sh fs2_replace "$path" "" "" "" "" "" "" "" >/tmp/fs2t-apply.log 2>&1
	rc=$?
	if [ "$rc" != "0" ]; then
		log "   ! не удалось применить $name (rc=$rc)"
		echo "$name|0|0|$path" >> "$RAW"
		continue
	fi
	sleep 2
	set -- $(check_all)
	ok="$1"; tot="$2"
	if [ -f "$STOP" ]; then
		break
	fi
	echo "$name|$ok|$tot|$path" >> "$RAW"
	log "   $name -> $ok/$tot"
done < "$Z/candidates"

# Восстанавливаем исходную стратегию
if [ -s "$Z/original" ]; then
	orig="$(head -n 1 "$Z/original" | tr -d '\r\n')"
	if [ -n "$orig" ]; then
		log "==> Возвращаю исходную стратегию: $orig"
		ZM_FS2_SYNC=1 /opt/zapret-manager-luci/backend.sh fs2_replace "$orig" "" "" "" "" "" "" "" >/tmp/fs2t-restore.log 2>&1 || true
	fi
fi

if [ -f "$STOP" ]; then
	log "==> Тест остановлен пользователем"
	finish 130
else
	log "==> Тест завершён, исходная стратегия восстановлена"
	finish 0
fi
exit 0
