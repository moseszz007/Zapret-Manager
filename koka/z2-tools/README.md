# WRT Remote: подбор и тест стратегий Zapret2 в панели Zapret Manager

Дополнение к Koka-слою (и к оригинальному Zapret Manager): добавляет на страницу
LuCI «Zapret Manager → Zapret2» две карточки и соответствующие ubus-методы
`zapret-manager`.

## Что добавляется

1. **«Подбор стратегий Zapret2»** — автопоиск через встроенный `zapret2-finder`:
   встроенный список сайтов или свои домены, уровни veryquick/quick/standard/force,
   видимый лог, результаты «исправлено X из Y хостов», «Лучшая стратегия» и
   применение как UCI-стратегия `wrt_finder` (нужные blob-ы подключаются
   автоматически, остальные стратегии по желанию отключаются).
   Методы: `z2f_status`, `z2f_start`, `z2f_stop`, `z2f_apply`, `z2f_remove`.

2. **«Тест стратегий Zapret2»** — аналог «Теста стратегий» Zapret v1, но на
   стратегиях из `/etc/config/zapret2`: режимы «Все сайты», «YouTube», «Свои сайты»,
   «Текущая конфигурация»; по очереди включает одну стратегию, перезапускает
   Zapret2 и проверяет сайты с роутера (8 потоков), считает `ok/total`, в конце
   восстанавливает исходные `enabled` и сортирует результаты; «Применить лучшую»
   или любую из списка.
   Методы: `z2t_status`, `z2t_start`, `z2t_stop`, `z2t_apply`, `z2t_clear`
   (фоновый `z2t-worker.sh`, состояние в `/opt/zapret-manager-luci/state/z2test`).

## Установка

```sh
scp -r koka/z2-tools/* root@192.168.1.1:/tmp/z2-tools/
ssh root@192.168.1.1 'sh /tmp/z2-tools/install.sh && rm -rf /tmp/z2-tools'
```

`koka/apply.sh` вызывает `z2-tools/install.sh` автоматически, если папка лежит
рядом. После установки обновите LuCI → Zapret Manager → Zapret2 через Ctrl+F5.

## Файлы

- `install.sh` — идемпотентный установщик/обновлятор (правит `mod/zapret.sh`,
  `backend.sh`, rpcd-скрипт `zapret-manager`, ACL, `zapret2.js`; оригиналы
  сохраняет в `/root/wrt-z2f-backup`).
- `z2f-mod.sh`, `z2f-rpc.js`, `z2f-card.js` — подбор через zapret2-finder.
- `z2t-mod.sh`, `z2t-rpc.js`, `z2t-card.js`, `z2t-worker.sh` — тест стратегий.

## Обновления Zapret Manager

Обновление пакета панели перезаписывает `backend.sh`, `mod/zapret.sh`, rpcd-скрипт,
ACL и `zapret2.js` — после обновления снова запустите `install.sh` (или
`koka/apply.sh`). Приложение WRT Remote (`moseszz007/wrt-remote`) использует те же
методы `z2f_*`/`z2t_*`, поэтому после установки в нём работают оба экрана.
