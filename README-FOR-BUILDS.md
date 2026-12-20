# Минимальная сборка FFmpeg для Audacity (MSVC, Windows)

Инструкция и скрипты для сборки из исходников четырёх DLL FFmpeg: `avutil`, `swresample`, `avcodec`, `avformat`.
Такой набор нужен Audacity, чтобы импортировать и экспортировать аудио в форматах, которых нет в самой программе (например, AAC/M4A, AC3, WMA), и доставать звук из контейнеров (mp4, mkv, mka).

Сборка получается компактной и самодостаточной: каждая DLL зависит только от соседних библиотек FFmpeg и системных библиотек Windows. Никаких `libwinpthread`, `zlib1`, `libbz2`, `libiconv` и других сторонних DLL рядом с ними держать не нужно.

Поддерживаются три архитектуры: **x64**, **x86** и **arm64**. Конфигурация отработана на x64, x86 и arm64 (версии FFmpeg 8.1 и 9.x). DLL для arm64 на реальном ARM-устройстве не запускались.

## Что получится

| Версия FFmpeg | avutil | swresample | avcodec | avformat |
|---|---|---|---|---|
| 8.1 | `avutil-60.dll` | `swresample-6.dll` | `avcodec-62.dll` | `avformat-62.dll` |
| 9.0, 9.1 | `avutil-61.dll` | `swresample-7.dll` | `avcodec-63.dll` | `avformat-63.dll` |

Audacity должна поддерживать ту версию FFmpeg, которую вы собираете (поддержка FFmpeg 9 появилась в alpha-версии Audacity).

### Что входит в сборку
Проверено командой `./configure` на `n9.1` с флагами из скрипта:
- Декодеры: AAC, MP2, MP3, AC3, E-AC3, ALAC, FLAC, Vorbis, Opus, WMA v2, PCM и другие встроенные. Opus декодируется нативным декодером FFmpeg (по исходникам он поддерживает и многоканальные дорожки до 8 каналов), поэтому в комплект входит `swresample`.
- Демультиплексоры: MP4/MOV, Matroska (mkv, mka), сырой AAC (ADTS) и другие встроенные.
- Лицензия сборки: **LGPL 2.1 или новее** (без `--enable-gpl` и `--enable-nonfree`, без сторонних кодеков).

### Ограничения
- Из-за `--disable-zlib` не читаются редкие файлы со сжатыми через zlib служебными данными (например, часть метаданных в MP4 или сжатые дорожки в MKV).
- Сетевые протоколы (http и другие) не отключались, поэтому `avformat` по-прежнему импортирует `WS2_32.dll`, `Secur32.dll`, `CRYPT32.dll`, `ncrypt.dll`, `bcrypt.dll`. Это системные библиотеки Windows.
- Ассемблерные оптимизации частично отключены (подробности ниже), для аудио это почти не влияет на скорость.

## Требования

- Windows 64-bit.
- **Git for Windows SDK** (https://github.com/git-for-windows/build-extra/releases/latest): bash-окружение с `pacman`. Далее предполагается папка `C:\git-sdk-64`. Внутри оболочки корень `/` соответствует `C:\git-sdk-64`, поэтому исходники FFmpeg, лежащие в `C:\git-sdk-64\ffmpeg`, видны как `/ffmpeg`.
- **Visual Studio** (Community подойдёт) с рабочей нагрузкой **«Разработка классических приложений на C++»**:
  - Средства сборки MSVC для x64/x86;
  - Пакет SDK для Windows 10/11;
  - для arm64 дополнительно: «Средства сборки MSVC для ARM64/ARM64EC (последняя версия)» (вкладка «Отдельные компоненты» в Visual Studio Installer). После обновления Visual Studio проверьте, что этот компонент есть и для новой версии MSVC (см. «Частые проблемы»).

  Остальные компоненты (ATL, MFC, профилирование, CMake, IntelliCode, vcpkg, AddressSanitizer, JIT-отладчик, Copilot, тестовые адаптеры) для сборки не нужны, их можно снять.
- Свободного места нужно немного: исходники FFmpeg и сборка занимают ориентировочно 1–2 ГБ.

## Подготовка

### 1. Пакеты в Git SDK
Откройте `C:\git-sdk-64\mingw64.exe` и выполните:
```bash
pacman -Syu
pacman -S mingw-w64-x86_64-toolchain mingw-w64-x86_64-nasm mingw-w64-x86_64-pkg-config git make diffutils
```
Если планируется сборка x86, откройте `C:\git-sdk-64\mingw32.exe` и выполните:
```bash
pacman -S mingw-w64-i686-toolchain mingw-w64-i686-nasm mingw-w64-i686-pkg-config
```
Компилирует код MSVC, а не GCC. Пакеты выше ставились при проверке, минимально необходимый набор отдельно не определялся. Если `pacman` не может скачать базы (`Operation too slow`), помогает VPN или смена зеркала.

### 2. Исходники FFmpeg
В окне `mingw64.exe`:
```bash
cd /
git clone https://github.com/FFmpeg/FFmpeg.git ffmpeg
cd ffmpeg
git checkout n9.1
git describe --tags      # должно вывести n9.1
```
Используйте GitHub-зеркало: `git.ffmpeg.org` у части пользователей недоступен по TLS. Сообщение о `detached HEAD` после `checkout` нормально.

### 3. Лаунчеры
В папке `launchers/` три батника. Каждый настраивает окружение MSVC и открывает нужное окно mingw:

| Файл | Архитектура | Скрипт MSVC | Окно |
|---|---|---|---|
| `mingw64-msvc-x64.bat` | x64 | `vcvars64.bat` | mingw64 |
| `mingw32-msvc-x86.bat` | x86 | `vcvarsamd64_x86.bat` | mingw32 |
| `mingw64-msvc-arm64.bat` | arm64 | `vcvarsall.bat x64_arm64` | mingw64 |

В начале каждого файла две переменные: `VS_ROOT` (путь к Visual Studio, у VS 2026 это `...\Microsoft Visual Studio\18\Community`) и `SDK_ROOT` (путь к Git SDK). Если установка в другом месте, исправьте их. Если папку `Build` в Visual Studio не найти, имена файлов `vcvars*.bat` проверьте в `<VS_ROOT>\VC\Auxiliary\Build\`.

Батники сами задают `MSYS2_PATH_TYPE=inherit`: без этой переменной оболочка MSYS «забывает» путь к `cl.exe` и компилятор не находится.

Важно для x86: используется **кросс-набор x64_x86** (хост x64, цель x86), а не «x86 Native Tools» и не «x86_x64 Cross Tools». Эти два варианта запускают 32-битный `cl.exe` (`Hostx86`), на котором `configure` падает с `Segmentation fault`.

## Сборка

1. Запустите нужный лаунчер из `launchers/` двойным щелчком. Окно `cmd` можно закрыть, окружение уже унаследовано оболочкой.
2. Убедитесь, что компилятор подходящий:
   ```bash
   cl
   ```
   В первой строке должно быть `for x64`, `for x86` или `for ARM64`. Для x86 `where cl.exe` должен первым показать путь с `Hostx64\x86`.
3. Скачайте скрипты (клонируйте репозиторий или распакуйте архив с GitHub) и запустите сборку из его папки. Если клонировать в домашнюю папку (`~` — это `%USERPROFILE%`):
   ```bash
   git clone https://github.com/koctik-2017/new-ffmpeg-plugin-for-audacity.git ~/new-ffmpeg-plugin-for-audacity
   cd ~/new-ffmpeg-plugin-for-audacity
   bash build-ffmpeg.sh
   ```
   Выберите архитектуру: `1` (или просто Enter) — x64, `2` — x86, `3` — arm64. Можно без вопросов: `bash build-ffmpeg.sh 2`.
4. Архитектуры собирайте по очереди и для каждой открывайте свой лаунчер. Исходники общие, поэтому параллельно собирать нельзя. Скрипт сам делает `make distclean`, если находит следы предыдущей сборки.

Если исходники лежат не в `/ffmpeg`, задайте путь: `FFMPEG_SRC=/путь/к/ffmpeg bash build-ffmpeg.sh`.

Готовые файлы устанавливаются в отдельные папки, сборки не перезаписывают друг друга:

| Архитектура | Папка с DLL |
|---|---|
| x64 | `/mingw64/ffmpeg-build-msvc-x64/bin` (`C:\git-sdk-64\mingw64\ffmpeg-build-msvc-x64\bin`) |
| x86 | `/mingw32/ffmpeg-build-msvc-x86/bin` |
| arm64 | `/mingw64/ffmpeg-build-msvc-arm64/bin` |

Предупреждения MSVC при компиляции (например, `C4334`: результат 32-разрядного сдвига неявно преобразуется в 64-разрядный) для FFmpeg обычны и на результат не влияют. Важны только сообщения `error`.

## Проверка результата

В папке `bin` должны лежать четыре файла (для 9.x: `avutil-61.dll`, `swresample-7.dll`, `avcodec-63.dll`, `avformat-63.dll`).

Зависимости (для x64 и x86):
```bash
objdump -p avcodec-63.dll | grep "DLL Name"
```
Допустимы только соседние библиотеки FFmpeg (`avutil-*.dll`, `swresample-*.dll`) и системные библиотеки Windows (`KERNEL32.dll`, `msvcrt.dll`, `ole32.dll`, `USER32.dll`, `bcrypt.dll`, `Secur32.dll`, `CRYPT32.dll`, `ncrypt.dll`, `WS2_32.dll`). Для arm64 `objdump` может не распознать файл, тогда в окне лаунчера используйте `dumpbin /dependents avcodec-63.dll`.

Флаги, с которыми собрана конкретная DLL, видны так:
```bash
strings avcodec-63.dll | grep -- "--toolchain"
```

## Подключение к Audacity

1. Положите `avutil-61.dll`, `swresample-7.dll`, `avcodec-63.dll` и `avformat-63.dll` в папку, где лежит Audacity (например, `C:\Program Files\Audacity`). Разрядность DLL должна совпадать с разрядностью Audacity: x64-DLL для 64-битной версии, x86 для 32-битной, arm64 для ARM-версии. Для другой версии FFmpeg имена файлов будут другими (см. таблицу выше). Библиотеку `swresample` Audacity сама не загружает (в списке версий в настройках её не будет), но она нужна `avcodec`, поэтому должна лежать рядом.
2. Запустите Audacity.
3. Откройте настройки программы, найдите пункт **Libraries / Библиотеки** и проверьте, отображаются ли номера версий библиотек FFmpeg, например: `F(63.16.100),C(63.24.100),U(61.19.100)`. Буквы обозначают библиотеки: `F` — `avformat`, `C` — `avcodec`, `U` — `avutil`. Если номера показаны, FFmpeg подключён.

## Что означают флаги

Общие для всех архитектур:

| Флаг | Зачем |
|---|---|
| `--toolchain=msvc` | Сборка компилятором MSVC. Исчезает зависимость от `libwinpthread` и рантайма MinGW (в сборке GCC из MSYS2 она остаётся всегда) |
| `--enable-shared --disable-static` | Собрать DLL, а не статические библиотеки |
| `--disable-programs --disable-doc` | Не собирать `ffmpeg.exe`/`ffprobe.exe` и документацию |
| `--disable-avdevice --disable-avfilter --disable-swscale` | Эти библиотеки Audacity не загружает; официальный плагин FFmpeg для Audacity собран так же |
| (без `--disable-swresample`) | `swresample` оставлена включённой: она нужна нативному декодеру Opus для ресемплинга кадров SILK. Если её отключить, декодер Opus отключается целиком (`CONFIG_OPUS_DECODER=0`) |
| `--disable-iconv --disable-lzma --disable-zlib --disable-bzlib` | Убирают зависимости от `libiconv`, `liblzma`, `zlib1`, `libbz2` |

Отдельно для архитектур:

| Архитектура | Флаги | Причина |
|---|---|---|
| x64 | `--arch=x86_64 --target-os=win64` | Стандартная сборка |
| x86 | `--arch=x86 --target-os=win32 --disable-x86asm` | Без `--disable-x86asm` `nasm` падает с `Segmentation fault` на `mpegvideoencdsp.o`. Код собирается на чистом C |
| arm64 | `--arch=aarch64 --target-os=win64 --enable-cross-compile --disable-asm` | ARM64-код нельзя запускать на x64, поэтому `configure` нужен `--enable-cross-compile`. Ассемблер ARM требует `gas-preprocessor`, поэтому `--disable-asm` (одного `--disable-neon` недостаточно) |

Значения `--target-os`: для MSVC используются `win32`/`win64`, а `mingw32`/`mingw64` относятся к GCC-сборке.

## Частые проблемы

| Симптом | Причина и решение |
|---|---|
| `cl.exe не найден` в начале скрипта | Окно mingw открыто не через лаунчер. Запустите батник из `launchers/` |
| `make distclean`: `ffbuild/config.mak: No such file` | На свежем клоне это нормально, скрипт такой вызов пропускает |
| `configure` на x86: `Segmentation fault`, `C compiler test failed` | Используется 32-битный `cl.exe` (`Hostx86`). Нужен кросс-набор `x64_x86` (`vcvarsamd64_x86.bat`) |
| `nasm` падает с `Segmentation fault` на x86 | Нужен флаг `--disable-x86asm` (в скрипте уже есть) |
| arm64: `cl.exe is unable to create an executable file` | Добавьте `--enable-cross-compile` (в скрипте уже есть) |
| arm64: `GNU assembler not found, install/update gas-preprocessor` | Добавьте `--disable-asm` (в скрипте уже есть) |
| arm64: `cl.exe is unable to create an executable file`, а в `ffbuild/config.log` в конце `LINK : fatal error LNK1104: не удается открыть файл "LIBCMT.lib"` | Для текущей версии MSVC не установлены инструменты ARM64 (часто после обновления Visual Studio: x64/x86 перешли на новую версию, а ARM64 остался на старой). Признаки: `cl` в окне arm64-лаунчера пишет `for x64`, в `echo "$LIB"` нет путей `...\MSVC\<версия>\lib\arm64`, а в `VC\Tools\MSVC\<версия>\bin\Hostx64` нет папки `arm64`. Решение: в Visual Studio Installer откройте «Изменить», вкладка «Отдельные компоненты», отметьте «Средства сборки MSVC для ARM64/ARM64EC (последняя версия)», примените изменения и запустите лаунчер заново |
| arm64: нужно временно собрать со старой версией MSVC | В `launchers/mingw64-msvc-arm64.bat` добавьте к вызову `vcvarsall.bat` параметр `-vcvars_ver=<версия>` (например, `-vcvars_ver=14.51`), если у этой версии есть `bin\Hostx64\arm64` и `lib\arm64`. После установки ARM64 для новой версии параметр уберите |
| `Unknown option "--disable-postproc"` | `libpostproc` удалена из FFmpeg, флаг убрать |
| `git clone` с `git.ffmpeg.org`: `TLS connect error` | Клонируйте с GitHub-зеркала (адрес выше) |
| bash ругается на `\r` в скрипте | У файла Windows-окончания строк: `sed -i 's/\r$//' build-ffmpeg.sh` |
| Audacity «не принимает» библиотеки | Проверьте: все четыре DLL лежат в папке Audacity; разрядность совпадает с Audacity; версия Audacity поддерживает FFmpeg этой версии; `objdump`/`dumpbin` не показывает лишних зависимостей |

## Приложение: FFmpeg 8.1 с патчем HE-AAC 960 (DAB+)

В 8.1 нет декодирования 960-кадрового HE-AAC (DAB+), в 9.0 оно уже есть. Чтобы получить 8.1 с этой поддержкой, перед сборкой выполните в `/ffmpeg`:
```bash
git checkout n8.1
git cherry-pick --no-commit c1b19ee69f2142bb4b098936cc7421d80b3db7e4
git status       # 7 изменённых файлов, без конфликтов
```
Имена DLL у 8.1 другие (таблица выше). Если `cherry-pick` просит имя автора, добавьте `--no-commit` (коммит не создаётся), либо задайте `GIT_AUTHOR_NAME="." GIT_AUTHOR_EMAIL="." GIT_COMMITTER_NAME="." GIT_COMMITTER_EMAIL="."`.

## Лицензия

Сборка содержит только LGPL-код FFmpeg. При распространении собранных DLL выполняйте условия LGPL: приложите текст лицензии, укажите версию и коммит FFmpeg, дайте ссылку на исходники и на конфигурацию сборки. Это не юридическая консультация. Подробности: https://ffmpeg.org/legal.html

Скрипты и документация этого репозитория распространяются под LGPL 2.1 (файл `LICENSE`). Собранные DLL — это FFmpeg под LGPL 2.1 или новее.
