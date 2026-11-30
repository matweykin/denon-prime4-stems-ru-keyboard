# Сборка и проверки

## База

- Оригинальный PRIME 4 (JC11), официальный Engine OS 5.3.0, Qt 6.7.2.
- Исходники EngineX: `472a414df386ee05fc77eff03cb5146dc15cedcb`.
- Проверенный выпуск EngineX: `v5.3.0.5-r1`.
- Хеши штатных ресурсов: `mods/ru-keyboard/upstream-sha256.json`.

Интерфейс извлекается статически, без выполнения ARM-кода. Извлечённые оригинальные ресурсы и образы не входят в репозиторий.

## Подготовка на Mac

```sh
git clone https://github.com/matweykin/denon-prime4-stems-ru-keyboard.git
cd denon-prime4-stems-ru-keyboard
git clone https://github.com/Cd1s/EngineX-OS.git EngineX-OS
git -C EngineX-OS checkout 472a414df386ee05fc77eff03cb5146dc15cedcb
python3 -m venv .venv
.venv/bin/pip install -r requirements-lab.txt
mkdir -p work
```

Официальный образ PRIME4 5.3.0 берётся из [PrimeUpdates.xml](https://autoupdate.airmusictech.com/PrimeUpdates.xml) и сохраняется как `work/PRIME4-stock.img`. Если актуальная запись уже указывает другую версию, нужен именно проверенный образ 5.3.0. Извлекатель откажется принимать другой SHA-256; поддержку новой базы нужно исследовать отдельно.

```sh
.venv/bin/python tools/prepare_lab.py work/PRIME4-stock.img
.venv/bin/python tests/test_keyboard_runtime.py
TEST_STOCK=1 .venv/bin/python tests/test_keyboard_runtime.py KeyboardRuntimeTest.test_09_stock_restore
.venv/bin/python tools/build_mod.py
```

Тесты используют реальный Qt Virtual Keyboard и синтезированные нажатия. Planck, палитра и ColoredImage заменены заглушками; это не запуск полного приложения Engine на Mac. Подробнее в [VALIDATION.md](VALIDATION.md).

Регрессионный тест:

```sh
TEST_STOCK=1 .venv/bin/python tests/test_keyboard_runtime.py KeyboardRuntimeTest.test_01_mixed_unicode_input
```

На штатной клавиатуре он **должен завершиться ошибкой** из-за отсутствия RU-кнопки. Обычный следующий запуск тестов снова собирает стенд с модом.

## Проверка пакета загрузчиком EngineX

Нужен Go 1.26. Все записи менеджера ограничены временной папкой; к пульту этот тест не подключается.

```sh
cd EngineX-OS
go run ../tests/mod_manager_check.go ../dist/ru-keyboard-0.1.1.tar.gz
```

## Пакет

`tools/build_mod.py` сверяет три исходных хеша, проверяет манифест и собирает воспроизводимый `.tar.gz`. Менеджер на пульте не проверяет совместимость по этим хешам автоматически: после обновления EngineX нужна повторная проверка.

На устройстве достаточно QML: мод не содержит lifecycle-скриптов, сетевых запросов, изменения базы или аудиохуков.
