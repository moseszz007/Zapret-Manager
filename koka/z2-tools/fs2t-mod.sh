
# WRT-Remote fs2t: подбор/тест стратегий Flowseal 2.0 (без категорий, общий прогон)
# Вставляется в конец /opt/zapret-manager-luci/mod/zapret.sh

fs2t_status() {
	local dir="$ZM_STATE_DIR/fs2test" running=false done=false phase="idle" rc=""
	local total=0 index=0 current="" log="" err="" started=0 updated=0
	local avail=true
	[ -f /opt/zapret-manager-luci/fs2t-worker.sh ] || avail=false
	if [ -f "$dir/run.pid" ] && kill -0 "$(cat "$dir/run.pid" 2>/dev/null)" 2>/dev/null; then
		running=true; phase="running"
	elif [ -f "$dir/done" ]; then
		done=true; phase="done"; [ -f "$dir/rc" ] && rc="$(tr -cd '0-9-' < "$dir/rc" 2>/dev/null)"
	elif [ -f "$dir/progress" ]; then
		phase="starting"
	fi
	[ -f "$dir/progress" ] && IFS='|' read -r index total current < "$dir/progress" 2>/dev/null
	[ -f "$dir/log" ] && log="$(tail -n 30 "$dir/log" 2>/dev/null)"
	[ -f "$dir/err" ] && err="$(tail -n 4 "$dir/err" 2>/dev/null)"
	[ -f "$dir/run.pid" ] && started="$(date -r "$dir/run.pid" +%s 2>/dev/null || echo 0)"
	[ -f "$dir/log" ] && updated="$(date -r "$dir/log" +%s 2>/dev/null || echo 0)"
	printf '{"available":%s,"running":%s,"done":%s,"phase":"%s","rc":"%s","index":%s,"total":%s,"current":"%s","started":%s,"updated":%s,"log":"%s","error":"%s","results":[' \
		"$avail" "$running" "$done" "$phase" "$(esc "$rc")" "${index:-0}" "${total:-0}" "$(esc "$current")" "${started:-0}" "${updated:-0}" "$(esc_ml "$log")" "$(esc_ml "$err")"
	local sep="" line name ok tot path
	if [ -f "$dir/results" ]; then
		while IFS='|' read -r name ok tot path; do
			[ -n "$name" ] || continue
			printf '%s{"name":"%s","ok":%s,"total":%s,"path":"%s"}' "$sep" "$(esc "$name")" "${ok:-0}" "${tot:-0}" "$(esc "$path")"
			sep=","
		done < "$dir/results"
	fi
	printf ']}'
}

fs2t_start() {
	local dir="$ZM_STATE_DIR/fs2test"
	[ -f /opt/zapret-manager-luci/fs2t-worker.sh ] || { echo '{"error":"fs2t-worker.sh не установлен"}'; return 1; }
	if [ -f "$dir/run.pid" ] && kill -0 "$(cat "$dir/run.pid" 2>/dev/null)" 2>/dev/null; then
		echo '{"ok":true,"already":true}'; return 0
	fi
	mkdir -p "$dir"
	rm -f "$dir/done" "$dir/stop" "$dir/rc" "$dir/results" "$dir/progress" "$dir/log" "$dir/err"
	: > "$dir/log"
	# Фон: worker сам пишет run.pid
	( sh /opt/zapret-manager-luci/fs2t-worker.sh ) >/dev/null 2>&1 </dev/null &
	echo '{"ok":true,"started":true}'
}

fs2t_stop() {
	local dir="$ZM_STATE_DIR/fs2test"
	touch "$dir/stop" 2>/dev/null
	if [ -f "$dir/run.pid" ]; then
		local pid
		pid="$(cat "$dir/run.pid" 2>/dev/null)"
		[ -n "$pid" ] && kill "$pid" 2>/dev/null
	fi
	echo '{"ok":true}'
}

fs2t_apply() {
	local path="$1"
	[ -n "$path" ] || { echo '{"error":"Не указана стратегия"}'; return 1; }
	case "$path" in general*.bat) ;; *) echo '{"error":"Некорректная стратегия Flowseal 2.0"}'; return 1 ;; esac
	ZM_FS2_SYNC=1 /opt/zapret-manager-luci/backend.sh fs2_replace "$path" "" "" "" "" "" "" "" >/tmp/fs2t-apply.log 2>&1 || {
		echo '{"error":"Не удалось применить стратегию Flowseal 2.0"}'; return 1
	}
	printf '{"ok":true,"applied":"%s"}\n' "$(esc "$(basename "$path" .bat)")"
}

fs2t_clear() {
	local dir="$ZM_STATE_DIR/fs2test"
	if [ -f "$dir/run.pid" ] && kill -0 "$(cat "$dir/run.pid" 2>/dev/null)" 2>/dev/null; then
		echo '{"error":"Сначала остановите тест"}'; return 1
	fi
	rm -f "$dir/results" "$dir/progress" "$dir/log" "$dir/err" "$dir/done" "$dir/rc" "$dir/stop" "$dir/original" "$dir/candidates"
	echo '{"ok":true}'
}
