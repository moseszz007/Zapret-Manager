# >>> KOKA_DOH_BEGIN
# Koka: DNS Proxy на AdGuard dnsproxy вместо https-dns-proxy.
# doh_status отдаём из модуля doh (он подключается через _zmL doh).
doh_status() { _zmL doh && doh_status "$@"; }
# Старый canary-механизм https-dns-proxy больше не используется.
_dn_canary_doh_on() { return 1; }
# Домены DoH-серверов для обхода блокировок Zapret — из настроек dnsproxy.
_zo_doh_hosts() {
	{
		[ -n "${ZO_DOH_PLAN:-}" ] && printf '%s\n' "$ZO_DOH_PLAN"
		uci -q get dnsproxy.servers.upstream 2>/dev/null | tr ' ' '\n'
	} | awk '
		function add(u,   h) {
			if (u !~ /^https:\/\//) return
			h = tolower(u); sub(/^https:\/\//, "", h); sub(/[\/:?].*$/, "", h)
			if (h !~ /^[a-z0-9.-]*[a-z][a-z0-9.-]*$/ || (h in s)) return
			s[h] = 1; d[++n] = h
		}
		{ add($0) }
		END {
			if (!n) exit
			for (i = 1; i <= n; i++) {
				k = 0
				for (j = 1; j <= n; j++) if (j != i && length(d[i]) > length(d[j]) && substr(d[i], length(d[i]) - length(d[j])) == "." d[j]) k = 1
				if (!k) o = o (o == "" ? "" : ",") d[i]
			}
			print o
		}'
}
# <<< KOKA_DOH_END
