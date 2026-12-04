# Шрифты, встроенные в APK

Оба шрифта — subset **Latin + Cyrillic** (приложение локализовано RU/EN),
полный пайплайн обновления: `tools/fetch_fonts.ps1`
(скачивает пинненные релизы, проверяет SHA-256, сабсетит через fonttools).

| Файл                      | Семейство        | Вес | Источник                                    |
|---------------------------|------------------|-----|---------------------------------------------|
| Inter-Regular.ttf         | Inter            | 400 | rsms/inter v4.1 (SIL Open Font License 1.1) |
| Inter-Medium.ttf          | Inter            | 500 | rsms/inter v4.1                             |
| Inter-SemiBold.ttf        | Inter            | 600 | rsms/inter v4.1                             |
| Inter-Bold.ttf            | Inter            | 700 | rsms/inter v4.1                             |
| JetBrainsMono-Regular.ttf | JetBrains Mono   | 400 | JetBrains/JetBrainsMono v2.304 (OFL 1.1)    |
| JetBrainsMono-Medium.ttf  | JetBrains Mono   | 500 | JetBrains/JetBrainsMono v2.304              |
| JetBrainsMono-SemiBold.ttf| JetBrains Mono   | 600 | JetBrains/JetBrainsMono v2.304              |

- Веса соответствуют типографике `AppTypography` (+ переопределения в UI).
- Лицензии: `Inter-OFL.txt`, `JetBrainsMono-OFL.txt` — включены в APK через
  секцию `assets:` (обязательство OFL распространять лицензию с шрифтом).
  Reserved Font Name в обоих лицензиях не заявлен, поэтому сабсет с
  сохранением имён семейств легален.
- `google_fonts` удалён: шрифты больше не скачиваются при первом запуске.
