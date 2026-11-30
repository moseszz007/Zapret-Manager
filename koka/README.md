# Koka layer for Zapret Manager

Форк [StressOzz/Zapret-Manager](https://github.com/StressOzz/Zapret-Manager) под тему Koka.

## Что меняем

- Убираем отдельную веб-панель вне LuCI: `uhttpd.zmweb`, `/www/zm-webui.html`, `/www/zm/app.js`, `/www/zm/app.css`.
- Ставим свои LuCI-экраны в `/www/luci-static/resources/view/zapret-manager/` — карточки по категориям в стиле Koka.

## Как устроено

`main` — upstream + каталог `koka/`. Файлы upstream не правим, поэтому его обновления
не конфликтуют с нашими изменениями. Синхронизация — GitHub Actions
(`.github/workflows/sync-upstream.yml`): раз в сутки мержит `StressOzz/main` в наш `main`.

## Установка

1. Установить Zapret Manager штатным скриптом upstream.
2. Наложить слой Koka:

```sh
sh /root/Zapret-Manager/koka/apply.sh
```
