#!/usr/bin/env bash
set -e
cd "$(dirname "$0")" || exit 1

GAME="$PWD/solar-defense.html"
PORT=5173
URL="http://127.0.0.1:$PORT/solar-defense.html"

if [ ! -f "$GAME" ]; then
  echo "Не найден файл solar-defense.html рядом с этим скриптом."
  exit 1
fi

# Основной путь: Python-лаунчер сам поднимает/переиспользует HTTP-сервер
# на фиксированном порту. file:// не используем — он ломает PWA и origin.
if command -v python3 >/dev/null 2>&1; then
  exec python3 "$PWD/start-game.py" "$@"
fi
if command -v python >/dev/null 2>&1; then
  exec python "$PWD/start-game.py" "$@"
fi

server_up() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsS --max-time 1 "$URL" >/dev/null 2>&1
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 1 -O /dev/null "$URL" >/dev/null 2>&1
  else
    return 1
  fi
}

# Запасной путь без Python: статический сервер на том же порту.
if ! server_up; then
  if command -v ruby >/dev/null 2>&1; then
    (ruby -run -e httpd . -p "$PORT" >/dev/null 2>&1 &)
  elif command -v php >/dev/null 2>&1; then
    (php -S "127.0.0.1:$PORT" >/dev/null 2>&1 &)
  elif command -v busybox >/dev/null 2>&1; then
    (busybox httpd -f -p "$PORT" >/dev/null 2>&1 &)
  else
    echo "Для локального HTTP-сервера нужен Python 3, Ruby, PHP или busybox."
    echo "Через file:// игра не запускается: прогресс и PWA работают некорректно."
    exit 1
  fi
  sleep 1
fi

for browser in google-chrome google-chrome-stable chromium chromium-browser microsoft-edge brave-browser; do
  if command -v "$browser" >/dev/null 2>&1; then
    exec "$browser" "--app=$URL" --window-size=1280,800
  fi
done

if command -v xdg-open >/dev/null 2>&1; then
  exec xdg-open "$URL"
fi

echo "Откройте вручную: $URL"
