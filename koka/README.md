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
заменяются на `moseszz007/Zapret-Manager`. После обновления самой панели
(она перезаписывает свои файлы) запусти `apply.sh` ещё раз — он вернёт и
перенаправление, и LuCI-режим без веб-панели.

## Установка

1. Поставить Zapret Manager штатным установщиком upstream.
2. Наложить Koka-слой:

```sh
sh /root/Zapret-Manager/koka/apply.sh
```

Скрипт идемпотентен. После обновления Zapret Manager (если он перезаписал
`style.css`) достаточно запустить `apply.sh` ещё раз.

## Структура

```
koka/
  apply.sh              установка слоя на роутер
  luci/zapret-koka.css  оформление LuCI-страниц под Koka
.github/workflows/
  sync-upstream.yml     ежедневный merge upstream → наш main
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
