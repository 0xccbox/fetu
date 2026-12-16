# Пример заголовков панели («уровень 0»)

Если в подписке **нет** дашборда `cabinet`, блока `account`, объявлений `announcements` и ссылок `branding.links`, приложение берёт данные из стандартных заголовков HTTP-ответа подписки. Remnawave, Marzban, 3x-UI и подобные панели обычно уже отдают их сами — ничего писать не нужно.
Описание полей и ограничений: [ФОРМАТ_КАБИНЕТА.md, раздел «и»](../reference/ФОРМАТ_КАБИНЕТА.md).

## Ответ сервера на `GET https://sub.myvpn.example/sub/AbCdEf0123456789`

```http
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Profile-Update-Interval: 12
Profile-Title: base64:TXlWUE4gUHJv
Subscription-Userinfo: upload=1073741824; download=5368709120; total=107374182400; expire=1893456000
Profile-Web-Page-Url: https://myvpn.example/cabinet
Support-Url: https://t.me/myvpn_support
Announce: base64:0J/Qu9Cw0L3QvtCy0YvQtSDRgNCw0LHQvtGC0YsgMTAg0LTQtdC60LDQsdGA0Y8g0YEgMDM6MDAg0LTQviAwNDowMCAo0JzQodCaKS4g0KHQvtC10LTQuNC90LXQvdC40LUg0LzQvtC20LXRgiDQv9GA0LXRgNCy0LDRgtGM0YHRjyDQvdCwINC90LXRgdC60L7Qu9GM0LrQviDQvNC40L3Rg9GCLg==
```

## Что покажет приложение

| Заголовок | Результат |
|---|---|
| `Profile-Title: base64:TXlWUE4gUHJv` | заголовок плашки профиля (а также имя подписки в списке серверов, если формат не задаёт `name` в теле ответа): **MyVPN Pro** |
| `Subscription-Userinfo: upload=1073741824; download=5368709120; total=107374182400; expire=1893456000` | плитка трафика: использовано 6 ГБ из 100 ГБ; срок до 01.01.2030 |
| `Profile-Web-Page-Url` | ярлык «Личный кабинет» (группа «Кабинет») |
| `Support-Url` | ярлык «Поддержка» (группа «Поддержка») |
| `Announce: base64:…` | сообщение «Плановые работы 10 декабря с 03:00 до 04:00 (МСК). Соединение может прерваться на несколько минут.» на главном экране и в профиле |

`Announce` и `Profile-Title` можно передавать и обычным текстом, если он ASCII-совместим; для кириллицы и эмодзи используйте `base64:<UTF-8 в Base64>`.

## Как получить значения

```bash
# Announce / Profile-Title
printf 'Плановые работы 10 декабря' | base64 -w0   # → вставьте после "base64:"

# Subscription-Userinfo: байты и Unix-время (секунды)
upload=1073741824; download=5368709120; total=107374182400; expire=1893456000
# total=0 — безлимит; expire=0 — бессрочно
```

## Ограничения

- `Subscription-Userinfo` — до 512 символов; `Announce` — до 4096 символов (до декодирования), после очистки — до 600; `Profile-Title` — до 60.
- Ссылки проходят ту же проверку безопасности, что и в `cabinet` (только `https://` и `tg://`).
- Если в подписке есть дашборд `cabinet`, блок `account`, объявления `announcements` или ссылки `branding.links`, заголовки **полностью игнорируются**.
