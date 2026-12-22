# Русские оригиналы наёмников / Russian mercenary originals

Аудио в YaruncleAddons не поставляется. Каждый игрок самостоятельно распаковывает свой `sounds_voices.db0` Anomaly штатным converter в отдельный каталог. Нужен исходный архив, а не эффективные loose-файлы GAMMA: те же пути могут содержать английские замены. Скрипт ниже принимает готовую распаковку с подпапкой `sounds/`; он не скачивает и не распаковывает DB.

1. Распакуйте собственный архив штатным установленным converter (пример команды для Windows, замените три пути):

   `"C:\Tools\converter.exe" -unpack -xdb -dir "C:\Temp\voice-originals" "C:\Games\Anomaly\db\sounds\sounds_voices.db0"`

   Флаги соответствуют справке converter: `-unpack` — распаковка списка архивов, `-xdb` — формат DB/XDB, `-dir` — отдельный выходной каталог. Должен получиться `C:\Temp\voice-originals\sounds\characters_voice\human\killer_1` (и `killer_3`). Если используется Wine/CrossOver, запустите ту же команду через уже настроенный для converter launcher с Windows-путями; игра при этом не запускается. Не меняйте рабочую установку и исходный DB.
2. Для установки через MO2 на каждом компьютере соберите локальный архив из собственной распаковки и включите его в том же профиле, где активен YaruncleAddons. Команда создаёт отдельный ZIP, даже если основная сборка содержит только gamedata. Не публикуйте ZIP.

   `python3 tools/install_voice_ru.py --unpacked /path/to/own-unpacked --mo2-zip Yaruncle-Russian-Originals.zip`

   Либо создайте отдельный локальный мод, например `Yaruncle Russian Originals`, командой:

   `python3 tools/install_voice_ru.py --unpacked /path/to/own-unpacked --destination /path/to/MO2/mods/Yaruncle-Russian-Originals`

3. Включите этот мод на **каждом** клиенте и перезапустите игру. Выберите русский оригинал наёмника в общей странице MCM YaruncleAddons. Варианты «в противогазе» выбираются вручную; экипировка их не переключает.

Скрипт предварительно проверяет SHA256 всех оригиналов и затем копирует только белый список в `gamedata/sounds/characters_voice/trio_voice_ru/`. Существующие отличающиеся файлы не заменяет. Для повторной проверки добавьте `--verify-only`. Без исходного архива/полной установки недоступные категории не воспроизводятся и не заменяются английским голосом. Обычные NPC и английские варианты остаются прежними. Все участники должны использовать одинаковую версию addon и проверенные исходники, иначе недостающая точная запись у слушателя будет пропущена.

No audio is distributed. Every player must unpack their own original Anomaly `sounds_voices.db0` with the standard converter into a separate directory containing `sounds/`, run the shown `converter.exe -unpack -xdb -dir OUTPUT OWN_DB` command (replace the paths), then run the installer command above with Python 3.10+ and their own paths. The installer does not extract or download DB archives. Enable the resulting separate MO2 mod on every client and restart. It validates all original SHA256 digests before copying only the private Russian namespace. It refuses different existing files and never falls back to English. Use `--verify-only` to check an installation. Gas-mask voices are explicit manual choices, independent of equipped items.
