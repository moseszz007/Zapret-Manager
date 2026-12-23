'use strict';
'require view';
'require zapret-manager.common as zm';
var E = (function(raw) { return function() { var a = Array.prototype.slice.call(arguments), i = a.length - 1; if (i >= 1 && (typeof a[i] === 'string' || typeof a[i] === 'number')) a[i] = [ String(a[i]) ]; return raw.apply(null, a); }; })(window.E);

var PAGE_URL = '/cgi-bin/luci/admin/services/dnsproxy';
var DNSM_URL = '/cgi-bin/luci/admin/services/dns-manager';
var INTRO = 'Шифрованный DNS для всей сети: интернет-провайдер не видит DNS-запросы устройств и не может их подменить. Работает на открытом dnsproxy от AdGuard; тонкая настройка — в LuCI-приложении luci-app-dnsproxy.';

function hostOf(url) {
	var m = /^https?:\/\/([^\/]+)/.exec(url || '');
	return m ? m[1] : String(url || '');
}

function badge(cls, text) {
	return E('span', { 'class': 'zm-badge ' + cls }, [ E('span', { 'class': 'zm-dot' }), text ]);
}

function row(label, node) {
	return E('div', { 'class': 'zm-row' }, [ E('span', { 'class': 'zm-label' }, label), node ]);
}

return view.extend({
	load: function() {
		zm.injectCss();
		return zm.dohStatus();
	},

	render: function(data) {
		data = data || {};
		var wrap = E('div', { 'class': 'zm-wrap' });
		var card = E('div', { 'class': 'zm-card' });
		var logEl = E('pre', { 'class': 'zm-log' });
		var busy = false;

		function refresh() {
			return zm.dohStatus().then(function(res) {
				if (res && !res.error)
					data = res;
				render();
			}, function() { render(); });
		}

		function runJob(start, jobName, startText, okText, errText) {
			if (busy) { zm.toast('Дождитесь окончания текущей операции', 'warning'); return; }
			busy = true;
			render();
			zm.toast(startText, 'warning');
			Promise.resolve().then(start).then(function(res) {
				if (!res || res.error) {
					busy = false;
					render();
					zm.toast((res && res.error) || 'Роутер не ответил', 'error');
					return;
				}
				if (!res.started) { busy = false; render(); return; }
				logEl.classList.add('zm-show');
				zm.renderLog(logEl, '==> ' + startText);
				zm.pollJob(jobName, logEl, function(ok) {
					busy = false;
					zm.toast(ok ? okText : errText, ok ? 'info' : 'error');
					refresh();
				});
			}).catch(function() {
				busy = false;
				render();
				zm.toast('Роутер не ответил', 'error');
			});
		}

		function install() {
			runJob(function() { return zm.dohInstall(); }, 'doh_install',
				'Устанавливаем DNS Proxy (dnsproxy + luci-app-dnsproxy)',
				'DNS Proxy установлен', 'Ошибка установки DNS Proxy');
		}

		function remove() {
			zm.dialog({
				title: 'Удалить DNS Proxy?',
				danger: true,
				okText: 'Удалить',
				blocks: [ { type: 'list', title: 'Что произойдёт', items: [
					'Пакеты dnsproxy и luci-app-dnsproxy будут удалены',
					'Настройки DNS Proxy и выбранные серверы удалятся',
					'DNS роутера вернётся к обычным серверам — без шифрования'
				] } ]
			}).then(function(v) {
				if (v) runJob(function() { return zm.dohRemove(); }, 'doh_remove',
					'Удаляем DNS Proxy', 'DNS Proxy удалён', 'Ошибка удаления DNS Proxy');
			});
		}

		function applyPreset(id) {
			runJob(function() { return zm.dohSet(id); }, 'doh_set',
				'Применяем серверы DNS Proxy — ' + id,
				'Серверы DNS Proxy обновлены', 'Не удалось применить серверы DNS Proxy');
		}

		function doPower(on) {
			runJob(function() { return zm.dohPower(on ? 'on' : 'off'); }, 'doh_power',
				on ? 'Запускаем DNS Proxy…' : 'Останавливаем DNS Proxy…',
				on ? 'DNS Proxy запущен' : 'DNS Proxy остановлен — DNS идёт без шифрования',
				on ? 'Не удалось запустить DNS Proxy' : 'Не удалось остановить DNS Proxy');
		}

		function power(on) {
			if (busy) { zm.toast('Дождитесь окончания текущей операции', 'warning'); return; }
			if (on) { doPower(true); return; }
			zm.dialog({
				title: 'Остановить DNS Proxy?',
				okText: 'Остановить',
				blocks: [ { type: 'list', title: 'Что произойдёт', items: [
					'DNS роутера пойдёт через обычные серверы провайдера, без шифрования',
					'dnsproxy остановится и не запустится сам после перезагрузки',
					'Серверы и настройки сохранятся'
				] } ]
			}).then(function(v) { if (v) doPower(false); });
		}

		function render() {
			card.innerHTML = '';

			if (data.dnsm) {
				zm.blockCard(card, 'DNS Proxy', INTRO, 'DNS на роутере настраивает DNS Manager — настройки DNS Proxy меняются в нём. Панель их не трогает, чтобы две программы не переписывали друг друга.');
				card.appendChild(E('div', { 'class': 'zm-actions' }, [
					E('a', { 'class': 'cbi-button', 'href': DNSM_URL, 'target': '_blank', 'rel': 'noopener' }, 'Открыть DNS Manager')
				]));
				wrap.appendChild(card);
				return;
			}

			card.appendChild(E('h3', {}, 'DNS Proxy (AdGuard dnsproxy)'));
			card.appendChild(E('p', { 'class': 'zm-hint', 'style': 'margin-top:-6px' }, INTRO));

			card.appendChild(row('Состояние', data.installed
				? (data.running ? badge('zm-ok', 'запущен') : (data.stopped ? badge('zm-warn', 'остановлен') : badge('zm-off', 'не запущен')))
				: badge('zm-off', 'не установлен')));
			card.appendChild(row('Пакет', data.installed
				? E('span', {}, [ 'dnsproxy', data.dnsproxy_version ? ' ' + data.dnsproxy_version : '' ])
				: E('span', { 'class': 'zm-hint' }, 'dnsproxy + luci-app-dnsproxy')));

			if (data.installed) {
				card.appendChild(row('LuCI-приложение', data.luci
					? E('span', {}, [ 'luci-app-dnsproxy', data.luci_version ? ' ' + data.luci_version : '' ])
					: badge('zm-warn', 'не установлено')));

				var presets = data.presets || [];
				var cur = null;
				presets.forEach(function(p) { if (p.id === data.preset) cur = p; });
				card.appendChild(row('Набор серверов', E('span', {}, cur ? cur.name : 'свои настройки')));

				var ups = (data.upstreams || []).map(hostOf).filter(Boolean);
				var uniql = [];
				ups.forEach(function(h) { if (uniql.indexOf(h) < 0) uniql.push(h); });
				card.appendChild(row('DNS-серверы', E('span', { 'class': 'zm-hint', 'style': 'overflow-wrap:anywhere; text-align:right' },
					uniql.length ? uniql.join(', ') : 'заданы в настройках LuCI')));

				card.appendChild(E('h4', { 'style': 'margin:16px 0 4px' }, 'Набор серверов DoH'));
				card.appendChild(E('p', { 'class': 'zm-hint', 'style': 'margin-top:0' }, 'Переключает основные серверы dnsproxy. Для своих правил, профилей и добавления серверов откройте LuCI-приложение DNS Proxy.'));
				card.appendChild(E('div', { 'class': 'zm-actions' }, presets.map(function(p) {
					return E('button', {
						'type': 'button',
						'class': 'cbi-button' + (data.preset === p.id ? ' cbi-button-action' : ''),
						'disabled': busy ? '' : null,
						'title': p.desc || p.name,
						'click': function() { if (!busy && data.preset !== p.id) applyPreset(p.id); }
					}, p.name);
				})));

				card.appendChild(E('div', { 'class': 'zm-actions' }, [
					data.running && !data.stopped
						? E('button', { 'type': 'button', 'class': 'cbi-button', 'disabled': busy ? '' : null, 'click': function() { power(false); } }, 'Остановить')
						: E('button', { 'type': 'button', 'class': 'cbi-button cbi-button-positive', 'disabled': busy ? '' : null, 'click': function() { power(true); } }, 'Запустить'),
					E('a', { 'class': 'cbi-button cbi-button-action', 'href': data.page || PAGE_URL, 'target': '_blank', 'rel': 'noopener' }, 'Настройки DNS Proxy'),
					E('button', { 'type': 'button', 'class': 'cbi-button cbi-button-remove', 'disabled': busy ? '' : null, 'click': remove }, 'Удалить')
				]));

				if (data.preset && cur && cur.desc)
					card.appendChild(E('p', { 'class': 'zm-hint' }, cur.desc));
			} else {
				card.appendChild(E('p', { 'class': 'zm-hint' }, 'Установит dnsproxy из официального репозитория OpenWrt и LuCI-приложение luci-app-dnsproxy с GitHub moseszz007/luci-app-dnsproxy, применит готовый конфиг Koka и переведёт DNS роутера на 127.0.0.1:5353.'));
				card.appendChild(E('div', { 'class': 'zm-actions' }, [
					E('button', { 'type': 'button', 'class': 'cbi-button cbi-button-positive', 'disabled': busy ? '' : null, 'click': install }, 'Установить DNS Proxy')
				]));
			}

			card.appendChild(logEl);
			wrap.appendChild(card);
		}

		render();
		return wrap;
	}
});
