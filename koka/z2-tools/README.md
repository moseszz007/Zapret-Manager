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
   стратегиях из `/etc/config/zapret2`; стратегии делятся по категориям:
   «Все сайты» — общие (v1–v10, V_circular, alt11, Default_*, Routerich_*, default),
   сайты: 18 популярных + dpi-checkers; «YouTube» — стратегии с hostlist YouTube
   (Yt, Yv*, YT_*, youtube), сайты YouTube/googlevideo; «Discord» — Discord-стратегии,
   сайты Discord; «Свои сайты» — общие стратегии по своим доменам; «Текущая
   конфигурация» — проверка текущего конфига. UDP/QUIC-стратегии пропускаются
   (проверка по HTTPS/TCP). По очереди включается одна стратегия, Zapret2
   перезапускается, сайты проверяются с роутера (8 потоков), считается `ok/total`,
   в конце исходные `enabled` восстанавливаются, результаты сортируются;
   «Применить лучшую» или любую из списка — меняются только стратегии той же
   категории (остальные категории и UDP/QUIC-стратегии не трогаются).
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
- `z2-bootfix.sh` / `zapret2-bootfix.sh` — фикс запуска Zapret2 после перезагрузки
  роутера с PPPoE: `boot()` ждёт default route, в init добавлена команда
  `reload_ifsets`, ставится hotplug `/etc/hotplug.d/iface/90-zapret2` (обновляет
  nft-сет `wanif` при ifup/ifdown WAN). Без него после ребута Zapret2 «запущен»,
  но nft-сеть `wanif` пуст и обход не работает. `koka/apply.sh` запускает его
  автоматически, а `install.sh` дополнительно прописывает вызов фикса в
  `do_install_zapret2` — после установки/обновления Zapret2 через Zapret Manager
  фикс применяется сам (скрипт лежит в `/opt/zapret-manager-luci/z2-bootfix.sh`).

## Обновления Zapret Manager

Обновление пакета панели перезаписывает `backend.sh`, `mod/zapret.sh`, rpcd-скрипт,
ACL и `zapret2.js` — после обновления снова запустите `install.sh` (или
`koka/apply.sh`). Приложение WRT Remote (`moseszz007/wrt-remote`) использует те же
методы `z2f_*`/`z2t_*`, поэтому после установки в нём работают оба экрана.
