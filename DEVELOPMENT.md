# Сборка и проверка

## Точная база

- Устройство: оригинальный Denon DJ PRIME 4 (JC11).
- Базовый Engine OS: 5.3.0; Qt: 6.7.2.
- EngineX: подписанный релиз `v5.3.0.5-r1`, исходники `472a414df386ee05fc77eff03cb5146dc15cedcb`.
- Поддерживаемый EngineX image SHA-256: `a76b3eaefdb24dab01ec70f2316c0809a6b25d281fa6c03d751437463a1f25e6`.
- Штатные ресурсы экранной клавиатуры: `mods/ru-keyboard/upstream-sha256.json`.

Образ и UI-паки читаются статически через файловую систему контейнера. ARM-программы не запускаются. Полные образы в Git не включены.

## Подготовка

Поместите точный подписанный PRIME 4 образ EngineX сюда:

```text
work/install-5.3.0.5-r1/PRIME4-5.3.0.5-EngineX-OS-Denon-PRIME-4-JC11-Update.img
```

Создайте `.venv`, установите пакеты из `requirements-lab.txt`, затем извлеките EngineX UI pack и соберите мод:

```sh
.venv/bin/python tools/build_russian_ui.py --extract
.venv/bin/python tools/package_release.py
```

Сборщик берёт оригинальный EngineX `packs/en`, не меняет закрытый `Engine` ELF и переводит только literal-текст QML, разрешённый таблицей строк. Строки, используемые в сравнении/логике, и динамические названия музыки сохраняются. Слова Hot Cue, Cue, Loop, Beat Jump, Sync, Stems и другие DJ-термины оставлены в английском там, где это привычнее в работе.

Небольшие QML-ресурсы добавляются в штатный Mod Hub overlay. `EmbeddedMain.qml` превышает лимит 512 KiB на QML-файл Mod Hub, поэтому отдельный короткий lifecycle-скрипт сверяет его исходный SHA-256, делает резервную копию в `/data/enginex/ui/ru-keyboard-backup` и атомарно заменяет файл в пользовательском каталоге `packs/en`. При выключении он возвращает исходный файл. Если хеш не совпадает или другой мод уже накладывает тот же файл, скрипт прекращает работу без перезаписи.

## Контроль

```sh
.venv/bin/python tools/package_release.py
sh -n mods/ru-keyboard/install-ui.sh
```

Загрузчик `pkg/mods` можно использовать для проверки архива без запуска device lifecycle-скрипта:

```sh
cd EngineX-OS
go run ../tests/mod_manager_check.go ../dist/ru-keyboard-0.2.0.tar.gz
```

Qt-стенд и предыдущая проверка клавиатуры описаны в [VALIDATION.md](VALIDATION.md). Локальная сборка или проверка мода не подтверждает поведение нового перевода на физическом пульте; это отдельный этап.
