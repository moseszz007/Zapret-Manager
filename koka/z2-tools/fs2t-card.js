		/* WRT-Remote fs2t: подбор стратегий Flowseal 2.0 (без категорий) */
		function fs2StrategyTestCard(view) {
			var busy = false, st = null, timer = null, startedAt = 0;
			var msg = E('p', { 'class': 'zm-hint zm-z2-sum' });
			var pre = E('pre', { 'class': 'zm-log zm-show', 'style': 'margin:8px 0 0;max-height:160px;overflow:auto;white-space:pre-wrap' });
			var resBox = E('div', {});
			var startB = E('button', { 'class': 'cbi-button cbi-button-action', 'click': doStart }, 'Подобрать стратегии');
			var stopB = E('button', { 'class': 'cbi-button cbi-button-remove', 'click': doStop }, 'Остановить');
			var refB = E('button', { 'class': 'cbi-button', 'click': function() { load(); } }, 'Обновить');
			var clrB = E('button', { 'class': 'cbi-button', 'click': doClear }, 'Очистить результат');
			var node = E('div', { 'class': 'zm-card zm-z2-editor zm-z2-test' }, [
				E('h3', {}, 'Подбор стратегий Flowseal 2.0'),
				E('p', { 'class': 'zm-hint' }, 'Перебирает стратегии Flowseal 2.0 по одной: применяет стратегию, перезапускает Zapret2 и проверяет доступность сайтов (общий список + YouTube + Discord, без разделения на категории). После теста исходная стратегия возвращается. Выберите лучшую из результатов и примените её.'),
				E('div', { 'class': 'zm-actions' }, [ startB, stopB, refB, clrB ]),
				msg, pre, resBox
			]);
			function say(t, bad) { msg.textContent = t || ''; msg.style.color = bad ? '#b00020' : ''; }
			function running() { return !!(st && st.running); }
			function labelOf(name) { return name || ''; }
			function sync() {
				var run = running();
				var avail = !st || st.available !== false;
				startB.disabled = busy || run || !avail;
				stopB.disabled = busy || !run;
				refB.disabled = busy;
				clrB.disabled = busy || run || !(st && st.done);
			}
			function drawResults() {
				if (!st) return;
				if (st.available === false) { say('Подбор стратегий Flowseal 2.0 не установлен — обновите Koka-слой.', true); pre.style.display = 'none'; return; }
				if (st.error && !running()) say(st.error, true);
				else if (running()) say('Тест: ' + (st.index || 0) + ' из ' + (st.total || 0) + (st.current ? ' — ' + labelOf(st.current) : '') + ' • ' + Math.floor((Date.now() - startedAt) / 1000) + ' с');
				else if (st.done && String(st.rc) === '130') say('Тест остановлен. Исходная стратегия восстановлена.');
				else if (st.done) say('Тест завершён: проверено стратегий ' + (st.total || 0) + ', с доступом к сайтам: ' + (st.results || []).filter(function(r) { return r.ok > 0; }).length + '. Исходная стратегия восстановлена.');
				else say('');
				var lg = String(st.log || '');
				pre.style.display = lg ? 'block' : 'none';
				pre.textContent = lg.split('\n').slice(-18).join('\n');
				pre.scrollTop = pre.scrollHeight;
				resBox.innerHTML = '';
				var rs = st.results || [];
				if (!rs.length) return;
				var best = rs[0];
				if (best && best.path) {
					resBox.appendChild(E('div', { 'style': 'margin-top:8px;padding:8px 0;border-top:1px solid rgba(128,128,128,.25)' }, [
						E('p', { 'class': 'zm-hint' }, 'Лучшая стратегия: ' + labelOf(best.name) + ' (' + best.ok + ' из ' + best.total + ' сайтов)'),
						E('button', { 'class': 'cbi-button cbi-button-positive', 'click': function() { doApply(best.path, best.name); } }, 'Применить лучшую')
					]));
				}
				resBox.appendChild(E('p', { 'class': 'zm-hint', 'style': 'margin-top:6px' }, 'Результаты (от лучшей к худшей):'));
				rs.forEach(function(r, i) {
					var row = [
						E('span', { 'class': 'zm-hint', 'style': 'margin-right:8px' }, (i + 1) + '.'),
						E('b', {}, labelOf(r.name)),
						E('span', { 'class': 'zm-hint' }, ' — ' + r.ok + '/' + r.total)
					];
					if (r.path) {
						row.push(E('button', { 'class': 'cbi-button cbi-button-action', 'style': 'margin-left:8px', 'click': function() { doApply(r.path, r.name); } }, 'Применить'));
					}
					resBox.appendChild(E('div', { 'style': 'padding:6px 0;border-top:1px solid rgba(128,128,128,.2);display:flex;align-items:center;flex-wrap:wrap;gap:4px' }, row));
				});
			}
			function applyState(s) {
				var wasRun = running();
				st = s || {};
				if (running() && !wasRun) startedAt = Date.now();
				if (!running()) startedAt = 0;
				drawResults();
				sync();
			}
			function load() { return fs2tStatus().then(applyState, function() { say('Нет ответа от бэкенда', true); }); }
			function doStart() {
				if (busy) return;
				busy = true; sync();
				fs2tStart().then(function(res) {
					busy = false;
					if (res && res.error) { say(res.error, true); zm.toast(res.error, 'error'); sync(); return; }
					zm.toast('Подбор стратегий Flowseal 2.0 запущен', 'info');
					startedAt = Date.now();
					load();
				}, function() { busy = false; sync(); zm.toast('Ошибка запуска', 'error'); });
			}
			function doStop() {
				if (busy) return;
				busy = true; sync();
				fs2tStop().then(function() { busy = false; zm.toast('Остановка...', 'info'); load(); }, function() { busy = false; sync(); });
			}
			function doApply(path, name) {
				if (busy || running()) return;
				busy = true; sync();
				fs2tApply(path).then(function(res) {
					busy = false;
					if (res && res.error) { zm.toast(res.error, 'error'); sync(); return; }
					zm.toast('Применена стратегия Flowseal 2.0: ' + (name || ''), 'success');
					sync();
				}, function() { busy = false; sync(); zm.toast('Ошибка применения', 'error'); });
			}
			function doClear() {
				if (busy || running()) return;
				busy = true; sync();
				fs2tClear().then(function() { busy = false; st = st || {}; st.results = []; st.done = false; st.log = ''; st.error = ''; drawResults(); sync(); }, function() { busy = false; sync(); });
			}
			timer = setInterval(function() { if (running()) load(); }, 3000);
			view.fs2tLoad = load;
			load();
			return node;
		}
