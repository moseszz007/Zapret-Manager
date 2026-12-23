# >>> KOKA_DOH_MOD_BEGIN
# DNS Proxy на AdGuard dnsproxy вместо https-dns-proxy (Koka-слой).
# Старые общие функции (_dn_*, _rb_*, _doh_locked, _doh_live* и т.д.) остаются
# выше в этом файле; здесь переопределены только действия DoH/статуса.

KDP_INIT="/etc/init.d/dnsproxy"
KDP_CONF="/etc/config/dnsproxy"
KDP_DEF_CONF="/opt/zapret-manager-luci/doh/dnsproxy.conf"
KDP_STATE_DIR="/opt/zapret-manager-luci/state"
KDP_STOP="$KDP_STATE_DIR/doh.stopped"
KDP_PRESET_FILE="$KDP_STATE_DIR/doh.preset"
KDP_DNSMASQ_BAK="$KDP_STATE_DIR/doh.dnsmasq"
KDP_LUCI_REPO="moseszz007/luci-app-dnsproxy"
KDP_LUCI_VER="2026.11.28-r4"
KDP_LUCI_PAGE="/cgi-bin/luci/admin/services/dnsproxy"

_kdp_installed() { [ -x /usr/bin/dnsproxy ] && [ -x "$KDP_INIT" ] && [ -f "$KDP_CONF" ]; }
_kdp_luci_installed() { [ -f /www/luci-static/resources/view/dnsproxy.js ] || _pkg_is_installed luci-app-dnsproxy; }
_kdp_running() { [ -x "$KDP_INIT" ] && "$KDP_INIT" running >/dev/null 2>&1; }

_kdp_pkg_ver() {
	if [ "$PKG" = apk ]; then
		apk info -v "$1" 2>/dev/null | head -n1 | sed "s/^$1-//"
	else
		opkg list-installed 2>/dev/null | awk -v p="$1" '$1 == p { print $3; exit }'
	fi
}

_doh_pkg() { _kdp_installed; }

_kdp_presets_json() {
	printf '%s' '[{"id":"koka","name":"Koka","desc":"Смешанный набор: зарубежные DoH/DoT/DoQ, российские сайты — через Яндекс DNS напрямую."},{"id":"cloudflare","name":"Cloudflare","desc":"Cloudflare DoH с запасным Quad9."},{"id":"quad9","name":"Quad9","desc":"Quad9 DoH с запасным Cloudflare."},{"id":"google","name":"Google","desc":"Google DoH с запасным Cloudflare."},{"id":"adguard","name":"AdGuard","desc":"AdGuard DNS (фильтрация рекламы и трекеров) с запасным Cloudflare."},{"id":"mixed","name":"Параллельно","desc":"Cloudflare, Quad9 и Google одновременно — отвечает самый быстрый."}]'
}

_kdp_write_default_conf() {
	mkdir -p /opt/zapret-manager-luci/doh
	if [ -s "$KDP_DEF_CONF" ]; then
		cp -f "$KDP_DEF_CONF" "$KDP_CONF"
	else
		cat > "$KDP_CONF" <<'KDP_CONF_EOF'
config dnsproxy 'global'
	option ipv6_disabled '1'
	list listen_addr '127.0.0.1'
	list listen_port '5353'
	option refuse_any '1'
	option upstream_mode 'parallel'
	option enabled '1'

config dnsproxy 'bogus_nxdomain'

config dnsproxy 'cache'
	option cache_optimistic '1'
	option size '8388608'
	option enabled '1'
	option min_ttl '300'
	option max_ttl '43200'

config dnsproxy 'servers'
	list bootstrap '1.1.1.1'
	list bootstrap '9.9.9.9'
	list fallback '77.88.8.8'
	list fallback '77.88.8.1'
	list upstream '[/ru/xn--p1ai/]77.88.8.1'
	list upstream '[/openwrt.org/]1.1.1.1'
	list upstream '[/ru/xn--p1ai/]77.88.8.8'
	list upstream 'https://cloudflare-dns.com/dns-query'
	list upstream 'https://dns.quad9.net/dns-query'
KDP_CONF_EOF
	fi
	chmod 644 "$KDP_CONF"
	uci -q commit dnsproxy >/dev/null 2>&1 || true
}

_kdp_apply_preset() {
	local id="$1"
	case "$id" in koka|cloudflare|quad9|google|adguard|mixed) ;; *) return 1 ;; esac
	mkdir -p "$KDP_STATE_DIR"
	if [ "$id" = koka ]; then
		_kdp_write_default_conf
	else
		[ -s "$KDP_CONF" ] || _kdp_write_default_conf
		uci -q set dnsproxy.global=dnsproxy
		uci -q set dnsproxy.global.ipv6_disabled='1'
		uci -q delete dnsproxy.global.listen_addr
		uci -q add_list dnsproxy.global.listen_addr='127.0.0.1'
		uci -q delete dnsproxy.global.listen_port
		uci -q add_list dnsproxy.global.listen_port='5353'
		uci -q set dnsproxy.global.refuse_any='1'
		uci -q set dnsproxy.global.enabled='1'
		uci -q set dnsproxy.servers=dnsproxy
		uci -q delete dnsproxy.servers.upstream
		uci -q delete dnsproxy.servers.bootstrap
		uci -q delete dnsproxy.servers.fallback
		uci -q delete dnsproxy.servers.upstream_mode
		case "$id" in
			cloudflare)
				uci -q add_list dnsproxy.servers.upstream='https://cloudflare-dns.com/dns-query'
				uci -q add_list dnsproxy.servers.bootstrap='1.1.1.1:53'
				uci -q add_list dnsproxy.servers.bootstrap='1.0.0.1:53'
				uci -q add_list dnsproxy.servers.fallback='https://dns.quad9.net/dns-query'
				uci -q set dnsproxy.servers.upstream_mode='load_balance' ;;
			quad9)
				uci -q add_list dnsproxy.servers.upstream='https://dns.quad9.net/dns-query'
				uci -q add_list dnsproxy.servers.bootstrap='9.9.9.9:53'
				uci -q add_list dnsproxy.servers.bootstrap='149.112.112.112:53'
				uci -q add_list dnsproxy.servers.fallback='https://cloudflare-dns.com/dns-query'
				uci -q set dnsproxy.servers.upstream_mode='load_balance' ;;
			google)
				uci -q add_list dnsproxy.servers.upstream='https://dns.google/dns-query'
				uci -q add_list dnsproxy.servers.bootstrap='8.8.8.8:53'
				uci -q add_list dnsproxy.servers.bootstrap='8.8.4.4:53'
				uci -q add_list dnsproxy.servers.fallback='https://cloudflare-dns.com/dns-query'
				uci -q set dnsproxy.servers.upstream_mode='load_balance' ;;
			adguard)
				uci -q add_list dnsproxy.servers.upstream='https://dns.adguard-dns.com/dns-query'
				uci -q add_list dnsproxy.servers.bootstrap='94.140.14.14:53'
				uci -q add_list dnsproxy.servers.bootstrap='94.140.15.15:53'
				uci -q add_list dnsproxy.servers.fallback='https://cloudflare-dns.com/dns-query'
				uci -q set dnsproxy.servers.upstream_mode='load_balance' ;;
			mixed)
				uci -q add_list dnsproxy.servers.upstream='https://cloudflare-dns.com/dns-query'
				uci -q add_list dnsproxy.servers.upstream='https://dns.quad9.net/dns-query'
				uci -q add_list dnsproxy.servers.upstream='https://dns.google/dns-query'
				uci -q add_list dnsproxy.servers.bootstrap='1.1.1.1:53'
				uci -q add_list dnsproxy.servers.bootstrap='9.9.9.9:53'
				uci -q add_list dnsproxy.servers.bootstrap='8.8.8.8:53'
				uci -q add_list dnsproxy.servers.fallback='https://dns.quad9.net/dns-query'
				uci -q set dnsproxy.servers.upstream_mode='parallel' ;;
		esac
		uci -q commit dnsproxy >/dev/null 2>&1 || return 1
	fi
	echo "$id" > "$KDP_PRESET_FILE"
	return 0
}

_kdp_detect_preset() {
	local ups c=0 q=0 g=0 a=0
	ups="$(uci -q get dnsproxy.servers.upstream 2>/dev/null)"
	case "$ups" in *'[/ru/'*|*'[/openwrt.org/]'*) echo koka; return 0 ;; esac
	case "$ups" in *cloudflare-dns.com*) c=1 ;; esac
	case "$ups" in *dns.quad9.net*|*dns10.quad9.net*) q=1 ;; esac
	case "$ups" in *dns.google*) g=1 ;; esac
	case "$ups" in *adguard-dns.com*) a=1 ;; esac
	if [ "$a" = 1 ] && [ $((c + q + g)) = 0 ]; then echo adguard
	elif [ $((c + q + g)) -gt 1 ]; then echo mixed
	elif [ "$c" = 1 ]; then echo cloudflare
	elif [ "$q" = 1 ]; then echo quad9
	elif [ "$g" = 1 ]; then echo google
	else echo custom; fi
}

_kdp_preset_get() {
	if [ -s "$KDP_PRESET_FILE" ]; then cat "$KDP_PRESET_FILE"; else _kdp_detect_preset; fi
}

_kdp_dnsmasq_save() {
	mkdir -p "$KDP_STATE_DIR"
	[ -f "$KDP_DNSMASQ_BAK" ] && return 0
	{
		printf 'noresolv=%s\n' "$(uci -q get 'dhcp.@dnsmasq[0].noresolv' 2>/dev/null)"
		printf 'servers=%s\n' "$(uci -q get 'dhcp.@dnsmasq[0].server' 2>/dev/null | tr '\n' ' ')"
	} > "$KDP_DNSMASQ_BAK"
}

_kdp_dnsmasq_on() {
	uci -q set 'dhcp.@dnsmasq[0].noresolv=1'
	uci -q delete 'dhcp.@dnsmasq[0].server'
	uci -q add_list 'dhcp.@dnsmasq[0].server=127.0.0.1#5353'
	uci -q commit dhcp
}

_kdp_dnsmasq_restore() {
	local no srv x others=""
	if [ -f "$KDP_DNSMASQ_BAK" ]; then
		no="$(sed -n 's/^noresolv=//p' "$KDP_DNSMASQ_BAK" | head -n1)"
		srv="$(sed -n 's/^servers=//p' "$KDP_DNSMASQ_BAK" | head -n1)"
		for x in $srv; do
			[ "$x" = '127.0.0.1#5353' ] && continue
			others="$others $x"
		done
	fi
	uci -q delete 'dhcp.@dnsmasq[0].server'
	uci -q delete 'dhcp.@dnsmasq[0].noresolv'
	if [ -n "$(echo $others)" ]; then
		[ -n "$no" ] && uci -q set "dhcp.@dnsmasq[0].noresolv=$no"
		for x in $others; do uci -q add_list "dhcp.@dnsmasq[0].server=$x"; done
	else
		uci -q set 'dhcp.@dnsmasq[0].noresolv=1'
		uci -q add_list 'dhcp.@dnsmasq[0].server=77.88.8.8'
		uci -q add_list 'dhcp.@dnsmasq[0].server=77.88.8.1'
	fi
	uci -q commit dhcp
}

_kdp_drop_old() {
	local r
	[ -x /etc/init.d/https-dns-proxy ] && { /etc/init.d/https-dns-proxy stop >/dev/null 2>&1; /etc/init.d/https-dns-proxy disable >/dev/null 2>&1; }
	killall https-dns-proxy >/dev/null 2>&1
	if _pkg_is_installed https-dns-proxy || _pkg_is_installed luci-app-https-dns-proxy || _pkg_is_installed luci-i18n-https-dns-proxy-ru; then
		echo "==> Убираем прежний https-dns-proxy"
		_zm_pkg_wipe luci-i18n-https-dns-proxy-ru luci-app-https-dns-proxy https-dns-proxy >/dev/null 2>&1 || true
	fi
	rm -f /etc/config/https-dns-proxy /etc/config/https-dns-proxy-opkg /etc/config/https-dns-proxy.apk-new /etc/init.d/https-dns-proxy \
		/opt/zapret-manager-luci/doh_failover /opt/zapret-manager-luci/doh_bootstrap /opt/zapret-manager-luci/doh_own /opt/zapret-manager-luci/doh_force \
		/tmp/zm-doh-failover.state /tmp/zm-doh-failover.events /tmp/zm-doh-bootfill.skip /tmp/zm-doh-bootfill.keep 2>/dev/null
	for r in $(uci -q -X show firewall 2>/dev/null | sed -n "s/^firewall\.\([^.=]*\)\.name='[^']*[Hh]ttps[-_ ]dns[-_ ]proxy[^']*'\$/\1/p" | sort -u); do
		uci -q delete "firewall.$r"
	done
	uci -q commit firewall >/dev/null 2>&1 || true
	_zm_cron_drop 'doh_watch|zm-dohwatch|https-dns-proxy' "DoH" >/dev/null 2>&1 || true
	_zm_dns_scrub '^127\.0\.0\.1#50[0-9][0-9]$' >/dev/null 2>&1 || true
}

_kdp_pkg_install() {
	_kdp_installed && return 0
	command -v _ensure_deps >/dev/null 2>&1 && _ensure_deps 2>/dev/null || true
	echo "==> Обновляем список пакетов"
	$UPDATE >&2 || true
	echo "==> Устанавливаем dnsproxy (оригинальный пакет AdGuard dnsproxy из OpenWrt)"
	$INSTALL dnsproxy >&2 || { echo "ОШИБКА: не удалось установить пакет dnsproxy"; return 1; }
	[ -x /usr/bin/dnsproxy ] || { echo "ОШИБКА: после установки нет /usr/bin/dnsproxy"; return 1; }
	return 0
}

_kdp_luci_install() {
	local ext asset url out json rc
	_kdp_luci_installed && return 0
	if [ "$PKG" = apk ]; then
		ext="apk"; asset="luci-app-dnsproxy-${KDP_LUCI_VER}.apk"
	else
		ext="ipk"; asset="luci-app-dnsproxy_${KDP_LUCI_VER}_all.ipk"
	fi
	url="https://github.com/$KDP_LUCI_REPO/releases/download/v$KDP_LUCI_VER/$asset"
	out="/tmp/zm-luci-dnsproxy.$ext"
	rm -f "$out"
	echo "==> Скачиваем luci-app-dnsproxy $KDP_LUCI_VER из $KDP_LUCI_REPO"
	if ! _zm_fetch "$url" "$out" 90; then
		echo "   ! Прямая ссылка не открылась — ищу последний релиз luci-app-dnsproxy"
		json="/tmp/zm-luci-dnsproxy.rel"
		url=""
		if _zm_fetch "https://api.github.com/repos/$KDP_LUCI_REPO/releases/latest" "$json" 30; then
			if [ "$ext" = ipk ]; then
				url="$(tr ',' '\n' < "$json" | sed -n 's/.*"browser_download_url"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | grep -E '/luci-app-dnsproxy_[^/]*_all\.ipk$' | head -n1)"
			else
				url="$(tr ',' '\n' < "$json" | sed -n 's/.*"browser_download_url"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | grep -E '/luci-app-dnsproxy-[^/]*\.apk$' | head -n1)"
			fi
			rm -f "$json"
		fi
		if [ -z "$url" ] || ! _zm_fetch "$url" "$out" 90; then
			echo "ОШИБКА: не удалось скачать luci-app-dnsproxy"
			rm -f "$out"
			return 1
		fi
	fi
	[ -s "$out" ] || { rm -f "$out"; echo "ОШИБКА: пустой файл luci-app-dnsproxy"; return 1; }
	if [ "$PKG" = apk ]; then
		mkdir -p /etc/apk/keys
		if [ ! -s /etc/apk/keys/luci-app-dnsproxy.rsa.pub ]; then
			_zm_fetch "https://github.com/$KDP_LUCI_REPO/releases/download/v$KDP_LUCI_VER/luci-app-dnsproxy.rsa.pub" /etc/apk/keys/luci-app-dnsproxy.rsa.pub 30 >/dev/null 2>&1 || true
		fi
		apk add --allow-untrusted "$out" >/tmp/zm-luci-dnsproxy.log 2>&1
		rc=$?
	else
		opkg install "$out" >/tmp/zm-luci-dnsproxy.log 2>&1
		rc=$?
		if [ "$rc" != 0 ]; then
			opkg install --force-depends "$out" >>/tmp/zm-luci-dnsproxy.log 2>&1
			rc=$?
		fi
	fi
	rm -f "$out"
	if [ "$rc" != 0 ]; then
		tail -n 4 /tmp/zm-luci-dnsproxy.log 2>/dev/null | sed 's/^/   /'
		echo "ОШИБКА: пакет luci-app-dnsproxy не установился"
		return 1
	fi
	rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null
	/etc/init.d/rpcd reload >/dev/null 2>&1 || true
	return 0
}

_kdp_restart_stack() {
	mkdir -p "$KDP_STATE_DIR"
	rm -f "$KDP_STOP"
	[ -x "$KDP_INIT" ] || return 1
	"$KDP_INIT" enable >/dev/null 2>&1
	_zm_run 30 "$KDP_INIT" restart >/dev/null 2>&1
	/etc/init.d/dnsmasq restart >/dev/null 2>&1
	_doh_wait_real 5353 10
}

do_doh_install() {
	local ok=0 p need=0 had=0 ups0=""
	_dnsm_guard || return 1
	[ -s "$KDP_CONF" ] && had=1
	_kdp_drop_old
	_kdp_pkg_install || return 1
	_kdp_luci_install || { echo "ОШИБКА: не удалось установить luci-app-dnsproxy"; return 1; }
	ups0="$(uci -q get dnsproxy.servers.upstream 2>/dev/null)"
	if [ "$had" = 0 ] || [ ! -s "$KDP_CONF" ] || [ -z "$ups0" ] || [ "$ups0" = "tls://1.1.1.1" ]; then
		need=1
	fi
	if [ "$need" = 1 ]; then
		echo "==> Применяю готовый конфиг DNS Proxy (Koka)"
		_kdp_apply_preset koka
	fi
	uci -q set dnsproxy.global=dnsproxy
	uci -q set dnsproxy.global.enabled='1'
	uci -q delete dnsproxy.global.listen_addr
	uci -q add_list dnsproxy.global.listen_addr='127.0.0.1'
	uci -q delete dnsproxy.global.listen_port
	uci -q add_list dnsproxy.global.listen_port='5353'
	uci -q commit dnsproxy >/dev/null 2>&1 || true
	_kdp_dnsmasq_save
	_kdp_dnsmasq_on
	if _kdp_restart_stack; then
		ok=1
	else
		echo "!! dnsproxy не ответил с текущими серверами — пробую другие наборы"
		for p in cloudflare quad9 google mixed; do
			_kdp_apply_preset "$p" || continue
			echo "==> Пробуем серверы: $p"
			if _kdp_restart_stack; then ok=1; break; fi
		done
	fi
	if [ "$ok" != 1 ]; then
		[ -x "$KDP_INIT" ] && { "$KDP_INIT" stop >/dev/null 2>&1; "$KDP_INIT" disable >/dev/null 2>&1; }
		_kdp_dnsmasq_restore
		/etc/init.d/dnsmasq restart >/dev/null 2>&1
		: > "$KDP_STOP"
		echo "!! Ни один сервер DoH не ответил — DNS Proxy выключен, DNS идёт через обычные серверы. Выберите другой набор серверов или проверьте настройки"
		_zo_doh_follow >/dev/null 2>&1 || true
		return 0
	fi
	if [ ! -s "$KDP_PRESET_FILE" ]; then _kdp_detect_preset > "$KDP_PRESET_FILE" 2>/dev/null || true; fi
	_zo_doh_follow >/dev/null 2>&1 || true
	echo "==> Готово: DNS Proxy (AdGuard dnsproxy) установлен и запущен"
	return 0
}

do_doh_remove() {
	local rc=0
	_dnsm_guard || return 1
	echo "==> Останавливаем DNS Proxy и возвращаем DNS напрямую"
	[ -x "$KDP_INIT" ] && { "$KDP_INIT" stop >/dev/null 2>&1; "$KDP_INIT" disable >/dev/null 2>&1; }
	killall dnsproxy >/dev/null 2>&1
	_kdp_dnsmasq_restore
	/etc/init.d/dnsmasq restart >/dev/null 2>&1
	echo "==> Удаляем пакеты dnsproxy и luci-app-dnsproxy"
	_zm_pkg_wipe luci-app-dnsproxy dnsproxy || rc=1
	_kdp_drop_old
	_zm_wipe /etc/config/dnsproxy /etc/config/dnsproxy-opkg /etc/config/dnsproxy.apk-new /etc/init.d/dnsproxy /usr/bin/dnsproxy /etc/capabilities/dnsproxy.json \
		"$KDP_STOP" "$KDP_PRESET_FILE" "$KDP_DNSMASQ_BAK" /tmp/zm-luci-dnsproxy.log /tmp/zm-luci-dnsproxy.rel || rc=1
	rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null
	/etc/init.d/rpcd reload >/dev/null 2>&1 || true
	_zo_doh_follow >/dev/null 2>&1 || true
	_zm_rm_done "$rc" "DNS Proxy"
	return $rc
}

doh_remove() {
	_dnsm_guard || return 1
	job_start doh_remove do_doh_remove
}

doh_install() {
	_dnsm_guard || return 1
	job_start doh_install do_doh_install
}

do_doh_power() {
	local mode="$1"
	_dnsm_guard || return 1
	_kdp_installed || { echo '{"error":"DNS Proxy не установлен"}'; return 1; }
	case "$mode" in
		off)
			mkdir -p "$KDP_STATE_DIR"
			: > "$KDP_STOP"
			"$KDP_INIT" stop >/dev/null 2>&1
			"$KDP_INIT" disable >/dev/null 2>&1
			_kdp_dnsmasq_restore
			/etc/init.d/dnsmasq restart >/dev/null 2>&1
			_zo_doh_follow >/dev/null 2>&1 || true
			printf '{"ok":true,"stopped":true}\n' ;;
		on)
			rm -f "$KDP_STOP"
			_kdp_dnsmasq_on
			"$KDP_INIT" enable >/dev/null 2>&1
			_zm_run 30 "$KDP_INIT" restart >/dev/null 2>&1
			/etc/init.d/dnsmasq restart >/dev/null 2>&1
			if _doh_wait_real 5353 10; then
				_zo_doh_follow >/dev/null 2>&1 || true
				printf '{"ok":true,"stopped":false}\n'
			elif _kdp_running; then
				printf '{"ok":true,"stopped":false,"warn":"%s"}\n' "$(esc "Служба запущена, но серверы пока не отвечают — проверьте настройки DNS Proxy")"
			else
				"$KDP_INIT" stop >/dev/null 2>&1
				"$KDP_INIT" disable >/dev/null 2>&1
				_kdp_dnsmasq_restore
				/etc/init.d/dnsmasq restart >/dev/null 2>&1
				: > "$KDP_STOP"
				echo '{"error":"dnsproxy не запустился — DNS возвращён напрямую, смотрите журнал роутера"}'; return 1
			fi ;;
		*) echo '{"error":"неизвестный режим"}'; return 1 ;;
	esac
}

doh_power() {
	_dnsm_guard || return 1
	job_start doh_power do_doh_power "$1"
}

do_doh_set() {
	local id="$1" old
	_dnsm_guard || return 1
	_kdp_installed || { echo '{"error":"Сначала установите DNS Proxy"}'; return 1; }
	case "$id" in koka|cloudflare|quad9|google|adguard|mixed) ;; *) echo '{"error":"неизвестный набор серверов"}'; return 1 ;; esac
	old="$(_kdp_preset_get 2>/dev/null)"
	_kdp_apply_preset "$id" || { echo '{"error":"не удалось применить настройки"}'; return 1; }
	if [ ! -f "$KDP_STOP" ]; then
		"$KDP_INIT" enable >/dev/null 2>&1
		_zm_run 30 "$KDP_INIT" restart >/dev/null 2>&1
		/etc/init.d/dnsmasq restart >/dev/null 2>&1
		if ! _doh_wait_real 5353 10; then
			if [ -n "$old" ] && [ "$old" != "$id" ]; then
				_kdp_apply_preset "$old" >/dev/null 2>&1
				_zm_run 30 "$KDP_INIT" restart >/dev/null 2>&1
				/etc/init.d/dnsmasq restart >/dev/null 2>&1
			fi
			echo '{"error":"Серверы не ответили — попробуйте другой набор или проверьте настройки DNS Proxy"}'
			return 1
		fi
	fi
	_zo_doh_follow >/dev/null 2>&1 || true
	printf '{"ok":true,"preset":"%s"}\n' "$id"
}

doh_set() {
	_dnsm_guard || return 1
	job_start doh_set do_doh_set "$1"
}

doh_force_set() {
	local f=false
	_kdp_installed || { echo '{"error":"DNS Proxy не установлен"}'; return 1; }
	_kdp_running && f=true
	printf '{"ok":true,"mode":"auto","force_dns":%s}\n' "$f"
}

doh_check() {
	_kdp_installed || { echo '{"skip":true}'; return 0; }
	if _doh_live_real 5353; then
		printf '{"ok":true,"port":5353}\n'
	else
		printf '{"ok":false,"port":5353,"error":"DNS на 127.0.0.1:5353 не отвечает"}\n'
	fi
}

doh_status() {
	local installed=false running=false stopped=false luci=false preset="custom" ups="" sep="" u n=0 mode="" dver="" lver="" force=false
	_kdp_installed && installed=true
	_kdp_running && running=true
	[ -f "$KDP_STOP" ] && stopped=true
	_kdp_luci_installed && luci=true
	if [ "$installed" = true ]; then
		preset="$(_kdp_preset_get 2>/dev/null)"
		[ -n "$preset" ] || preset="custom"
		mode="$(uci -q get dnsproxy.servers.upstream_mode 2>/dev/null)"
		for u in $(uci -q get dnsproxy.servers.upstream 2>/dev/null); do
			case "$u" in
				https://*)
					ups="$ups$sep\"$(esc "$u")\""
					sep=","; n=$((n + 1)) ;;
			esac
		done
		uci -q get 'dhcp.@dnsmasq[0].server' 2>/dev/null | grep -q '127\.0\.0\.1#5353' && force=true
		dver="$(_kdp_pkg_ver dnsproxy)"
		lver="$(_kdp_pkg_ver luci-app-dnsproxy)"
	fi
	printf '{"name":"%s","installed":%s,"running":%s,"stopped":%s,"preset":"%s","upstreams":[%s],"upstream_mode":"%s","luci":%s,"luci_version":"%s","dnsproxy_version":"%s","page":"%s","force_dns":%s,"presets":%s,"dnsm":%s,"steer_active":%s,"forkozz":%s,"fk_name":"%s","failover":{"mode":"normal"}}\n' \
		"AdGuard dnsproxy" "$installed" "$running" "$stopped" "$(esc "$preset")" "$ups" "$(esc "$mode")" "$luci" "$(esc "$lver")" "$(esc "$dver")" "$KDP_LUCI_PAGE" "$force" "$(_kdp_presets_json)" \
		"$(_dnsm_present && echo true || echo false)" \
		"$(command -v _doh_steer_active >/dev/null 2>&1 && _doh_steer_active && echo true || echo false)" \
		"$(_fk_installed && echo true || echo false)" "$(esc "$(command -v _fk_name >/dev/null 2>&1 && _fk_name 2>/dev/null || true)")"
}

# Заглушки: прежние возможности https-dns-proxy (bootstrap/failover/подбор/свои)
# больше не используются — настройки серверов живут в LuCI-приложении DNS Proxy.
doh_probe() { echo '{"skip":true}'; }
doh_boot_check() { echo '{"skip":true}'; }
doh_bootstrap_set() { echo '{"error":"Bootstrap DNS настраивается в LuCI-приложении DNS Proxy"}'; return 1; }
doh_failover_set() { echo '{"error":"Переключение серверов настраивается в LuCI-приложении DNS Proxy"}'; return 1; }
doh_own_set() { echo '{"error":"Свои серверы добавляются в LuCI-приложении DNS Proxy"}'; return 1; }
doh_watch() { return 0; }
_doh_fo_cron() { return 0; }
_doh_force_apply() { return 0; }
_doh_boot_fill() { return 0; }
_doh_boot_auto() { return 0; }
_doh_legacy_fix() { return 0; }
dns_presets_migrate() { return 0; }
# <<< KOKA_DOH_MOD_END
