#!/bin/bash
# NCode Codex: installs an already unpacked Intel High Sierra package.
# macOS 10.13-compatible, no administrator privileges or network access.
set -euo pipefail

fail() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }
path_line='case ":$PATH:" in *":$HOME/Applications/NCode-Codex/commands:"*) ;; *) export PATH="$HOME/Applications/NCode-Codex/commands:$PATH";; esac'
app="$HOME/Applications/NCode-Codex"
script_dir="$(cd -- "$(dirname -- "$0")" && pwd -P)"
[ "$#" -le 1 ] || fail "Укажи одну папку: bash Install-NCode.command '/путь/к/папке'"
if [ "$#" -eq 1 ]; then
  src="$1"
elif [ -f "$script_dir/bin/codex" ] && [ -f "$script_dir/codex-package.json" ]; then
  # The packaged installer sits beside bin/codex. Never confuse that fresh
  # package with an older extracted copy in ~/Downloads.
  src="$script_dir"
else
  src=""
  for candidate in "$HOME/Downloads/codex-high-sierra-x86_64" "$HOME/Downloads/NCode-Codex" "$script_dir/codex-high-sierra-x86_64"; do
    if [ -f "$candidate/bin/codex" ] && [ -f "$candidate/codex-package.json" ]; then
      real="$(cd -- "$candidate" && pwd -P)"
      if [ -n "$src" ] && [ "$src" != "$real" ]; then
        fail "Найдено несколько папок. Передай нужную явно: bash Install-NCode.command '/путь/к/папке'"
      fi
      src="$real"
    fi
  done
  [ -n "$src" ] || fail "Не найдена распакованная папка. Передай её путь первым аргументом."
fi
[ -d "$src" ] || fail "Папка не существует: $src"
src="$(cd -- "$src" && pwd -P)"
[ -f "$src/bin/codex" ] && [ -f "$src/codex-package.json" ] || fail "Это не распакованный NCode: нужны bin/codex и codex-package.json."
# Reject mixed extraction trees before executing anything. This manifest checks
# the five files from the build; the public release ZIP checksum authenticates
# the downloaded archive separately.
for binary in bin/codex bin/codex-code-mode-host bin/codex-exec-server bin/codex-responses-api-proxy codex-path/rg; do
  [ -f "$src/$binary" ] && [ ! -L "$src/$binary" ] && [ -x "$src/$binary" ] || fail "Неполный пакет: $binary"
done
manifest="$src/BIN-SHA256SUMS"
[ -f "$manifest" ] && [ ! -L "$manifest" ] || fail "Нет контрольных сумм BIN-SHA256SUMS. Распакуй новый ZIP в пустую папку."
/usr/bin/awk '
  BEGIN {
    allowed["bin/codex"]; allowed["bin/codex-code-mode-host"];
    allowed["bin/codex-exec-server"]; allowed["bin/codex-responses-api-proxy"];
    allowed["codex-path/rg"];
  }
  NF != 2 || length($1) != 64 || $1 !~ /^[[:xdigit:]]+$/ || !($2 in allowed) || seen[$2]++ { bad=1 }
  END { if (bad || NR != 5) exit 1 }
' "$manifest" || fail "Неверный формат BIN-SHA256SUMS. Распакуй новый ZIP."
(cd "$src" && /usr/bin/shasum -a 256 -c BIN-SHA256SUMS) || fail "Контрольные суммы не совпадают. Распакуй новый ZIP в пустую папку."
if [ "$(uname -s)" = Darwin ]; then
  [ "$(uname -m)" = x86_64 ] || fail "Этот архив предназначен для Intel Mac."
fi
printf 'Проверка версии перед переносом: '
version="$("$src/bin/codex" --version)" || fail "Этот бинарник не запускается. Файлы не перемещены."
printf '%s\n' "$version"
[ "$version" = 'codex-cli 0.180.0' ] || fail "Не та версия: ожидалась codex-cli 0.180.0. Файлы не перемещены."
"$src/codex-path/rg" --version >/dev/null || fail "bundled ripgrep не запускается."
mkdir -p "$HOME/Applications"
[ ! -L "$app" ] || fail "$app является символической ссылкой. Установка остановлена."
case "$src/" in "$app/"*) [ "$src" = "$app" ] || fail "Исходная папка внутри назначения.";; esac
case "$app/" in "$src/"*) [ "$src" = "$app" ] || fail "Назначение внутри исходной папки.";; esac
backup=""
if [ "$src" != "$app" ]; then
  if [ -e "$app" ]; then
    [ -d "$app" ] && [ -f "$app/bin/codex" ] && [ -f "$app/codex-package.json" ] || fail "В папке назначения лежит другой проект; он не изменён."
    backup="$app.backup.$(date +%Y%m%d-%H%M%S).$$"
    mv "$app" "$backup"
  fi
  if ! mv "$src" "$app"; then
    [ -z "$backup" ] || mv "$backup" "$app"
    fail "Не удалось переместить папку."
  fi
fi
# Keep the wrapper in the installation itself; no overwrite of other tools in ~/.local/bin.
mkdir -p "$app/commands"
wrapper="$app/commands/codex"
if [ -e "$wrapper" ] && ! grep -q '^# NCode managed launcher$' "$wrapper"; then
  fail "В commands/codex уже есть другой файл. Он не изменён."
fi
tmp="$(mktemp "$app/commands/.codex.XXXXXX")"
cat > "$tmp" <<'LAUNCHER'
#!/bin/bash
# NCode managed launcher
set -e
base="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
export PATH="$base/codex-path:$PATH"
exec "$base/bin/codex" "$@"
LAUNCHER
chmod 0755 "$tmp"
mv -f "$tmp" "$wrapper"
# Bash 3.2 and Zsh login profiles: select Bash's effective login file, preserve old contents.
bash_profile="$HOME/.bash_profile"
if [ ! -e "$bash_profile" ]; then
  if [ -e "$HOME/.bash_login" ]; then bash_profile="$HOME/.bash_login"
  elif [ -e "$HOME/.profile" ]; then bash_profile="$HOME/.profile"; fi
fi
for profile in "$bash_profile" "$HOME/.zshrc"; do
  [ ! -d "$profile" ] || fail "$profile — не файл."
  if ! grep -Fqx "$path_line" "$profile" 2>/dev/null; then
    printf '\n# NCode Codex launcher\n%s\n' "$path_line" >> "$profile"
  fi
done
printf '\nГотово: %s\n' "$app"
if [ -n "$backup" ]; then printf 'Предыдущая версия сохранена: %s\n' "$backup"; fi
"$wrapper" --version
printf '\nОткрой новое окно Терминала и набери codex.\nВ текущем окне можно выполнить:\n'
printf 'export PATH="$HOME/Applications/NCode-Codex/commands:$PATH"; hash -r; codex\n'
