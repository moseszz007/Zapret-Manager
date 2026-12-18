# Zapret Manager — Koka edition

Форк оригинального Zapret-Manager, адаптированный под тему
[Koka](https://github.com/moseszz007/luci-theme-koka).

## Что изменено

1. **Только LuCI.** Отдельная веб-панель выключена и удалена: `uhttpd.zmweb` на порту
   `7788`, `/www/zm-webui.html`, `/www/zm/app.js`, `/www/zm/app.css`. Ссылка «Web UI ↗»
   больше не появляется.
2. **Без автора и поддержки.** Убраны подпись автора, ссылки на его сайт и Telegram,
   страница «Спасибо и поддержка» (переход на неё ведёт на дашборд).
3. **Оформление Koka.** Родной дашборд собран в одну компактную карточку сверху
   (компоненты, система, события, версии), ниже — карточки разделов
   (`Обход блокировок`, `Сеть и DNS`, `Система`). Стили лежат в
   `koka/luci/zapret-koka.css`.
4. **Обновления оригинала.** Файлы upstream не правятся: всё наше — в каталоге
   `koka/`. GitHub Actions (`.github/workflows/sync-upstream.yml`) раз в сутки
   мержит `StressOzz/main` в наш `main`, поэтому обновления приходят без
   конфликтов с нашими изменениями.

## Обновления панели

`apply.sh` перенаправляет проверку и загрузку обновлений панели с оригинала на
этот форк: в `/opt/zapret-manager-luci` адреса `StressOzz/Zapret-Manager`
заменяются на `moseszz007/Zapret-Manager`. Туда же переводятся обёртки
`/usr/bin/zmw`, `/usr/bin/zms`, `/usr/bin/zmsA`, rpcd-скрипт и LuCI-страницы
(ссылки на `/releases/` не трогаются — релизов в форке нет).

Встроенное самообновление панели перезаписывает `backend.sh`, `mod/*.sh`,
rpcd-скрипт и LuCI-страницы (в том числе `style.css`), поэтому после него
Koka-слой, карточки Zapret2 и ссылки на форк пропадают. `install.sh` ставит
cron-сторож `/root/koka/guard.sh` (каждые 5 минут): он замечает подмену
`backend.sh` (сравнение md5 + маркеры правок) и сам заново запускает
`apply.sh`, возвращая слой. Само обновление при этом уже идёт с форка, потому
что `ZM_SCRIPT_URL` в установленном `backend.sh` переведён на него.

## Установка

1. Поставить Zapret Manager (из форка: `readme.md` → установка, или
   `Start_setup_OpenWrt.sh` → Zapret Manager — они качают установщик из
   `moseszz007/Zapret-Manager`).
2. Поставить Koka-слой вместе со сторожем:

```sh
sh /root/Zapret-Manager/koka/install.sh
```

(если каталог репозитория уже в `/root/koka` — `sh /root/koka/install.sh`).
Скрипт идемпотентен: копирует слой в `/root/koka`, применяет `apply.sh`,
добавляет строку `# koka-zm-guard` в `/etc/crontabs/root` и перезапускает cron.

## Структура

```
koka/
  apply.sh              установка слоя на роутер
  guard.sh              cron-сторож: вернуть слой после самообновления панели
  install.sh            установка в /root/koka + cron-сторож + apply.sh
  luci/zapret-koka.css  оформление LuCI-страниц под Koka
  z2-tools/             подбор/тест стратегий Zapret2, автофикс запуска после ребута
.github/workflows/
  sync-upstream.yml     ежедневный merge upstream → наш main + ссылки на форк
```

## Обновление форка

- Автоматически: workflow `sync-upstream` (04:00 UTC, вручную — `workflow_dispatch`).
- Вручную:

```sh
git remote add upstream https://github.com/StressOzz/Zapret-Manager.git
git fetch upstream main
git merge --no-edit upstream/main
git push origin main
```

Конфликтов не будет, пока upstream не создаст собственный каталог `koka/`.
