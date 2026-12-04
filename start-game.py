#!/usr/bin/env python3
"""Солнечная Оборона: Затмение — кросс-платформенный запуск в отдельном окне.

Скрипт поднимает локальный HTTP-сервер (нужен для PWA и service worker)
и открывает игру в режиме приложения Chrome/Edge/Chromium.
Если браузер с поддержкой app-режима не найден, игра откроется в обычном браузере.
"""

from __future__ import annotations

import argparse
import http.server
import os
import shutil
import socket
import subprocess
import sys
import threading
import urllib.request
import webbrowser
from pathlib import Path


BASE_DIR = Path(__file__).resolve().parent
DEFAULT_PORT = 5173
GAME_PAGE = "solar-defense.html"


def port_is_free(port: int, host: str = "127.0.0.1") -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        try:
            sock.bind((host, port))
            return True
        except OSError:
            return False


def server_has_game(port: int, host: str = "127.0.0.1") -> bool:
    """Проверяет, что на порте уже работает именно эта игра.

    Тогда повторный запуск переиспользует сервер и тот же origin —
    иначе localStorage с прогрессом оказался бы на другом адресе.
    """
    url = f"http://{host}:{port}/{GAME_PAGE}"
    try:
        with urllib.request.urlopen(url, timeout=0.8) as response:
            if response.status != 200:
                return False
            chunk = response.read(4096)
        return b"solar-defense" in chunk or "Солнечная Оборона".encode("utf-8") in chunk
    except Exception:
        return False


def pick_port(start: int) -> int:
    port = start
    while port < start + 50:
        if port_is_free(port):
            return port
        port += 1
    return start


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(BASE_DIR), **kwargs)

    def log_message(self, fmt: str, *args) -> None:
        pass


def find_app_browser() -> list[str] | None:
    """Возвращает команду запуска браузера в app-режиме или None."""
    system = sys.platform

    if system.startswith("win"):
        local = os.environ.get("LOCALAPPDATA", "")
        program_files = os.environ.get("ProgramFiles", r"C:\Program Files")
        program_files_x86 = os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")
        candidates = [
            os.path.join(local, r"Google\Chrome\Application\chrome.exe"),
            os.path.join(program_files, r"Google\Chrome\Application\chrome.exe"),
            os.path.join(program_files_x86, r"Google\Chrome\Application\chrome.exe"),
            os.path.join(program_files_x86, r"Microsoft\Edge\Application\msedge.exe"),
            os.path.join(program_files, r"Microsoft\Edge\Application\msedge.exe"),
            os.path.join(local, r"Microsoft\Edge\Application\msedge.exe"),
        ]
        for path in candidates:
            if path and os.path.isfile(path):
                return [path]
        for name in ("chrome", "msedge", "chromium"):
            found = shutil.which(name)
            if found:
                return [found]
        return None

    if system == "darwin":
        candidates = [
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
            "/Applications/Chromium.app/Contents/MacOS/Chromium",
            "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser",
        ]
        for path in candidates:
            if os.path.isfile(path):
                return [path]
        return None

    for name in ("google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "microsoft-edge", "brave-browser"):
        found = shutil.which(name)
        if found:
            return [found]
    return None


def open_game(url: str, app_mode: bool) -> str:
    if app_mode:
        browser = find_app_browser()
        if browser:
            try:
                subprocess.Popen(browser + [f"--app={url}", "--window-size=1280,800"])
                return "app"
            except OSError:
                pass
    webbrowser.open(url)
    return "browser"


def main() -> int:
    parser = argparse.ArgumentParser(description="Запуск «Солнечной Обороны» как приложения")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT, help="порт локального сервера")
    parser.add_argument("--no-browser", action="store_true", help="только запустить сервер")
    parser.add_argument("--browser", action="store_true", help="открыть в обычном браузере, без app-режима")
    args = parser.parse_args()

    if not (BASE_DIR / GAME_PAGE).is_file():
        print(f"Не найден файл игры: {BASE_DIR / GAME_PAGE}")
        return 1

    # Повторный запуск не должен менять адрес: прогресс в localStorage
    # привязан к origin (схема + хост + порт).
    if server_has_game(args.port):
        url = f"http://127.0.0.1:{args.port}/{GAME_PAGE}"
        print("Солнечная Оборона: Затмение")
        print(f"Сервер уже запущен: {url}")
        print("Использую существующий сервер — прогресс сохраняется.")
        if not args.no_browser:
            mode = open_game(url, app_mode=not args.browser)
            print("Игра открыта в отдельном окне приложения." if mode == "app"
                  else "Игра открыта в браузере.")
        return 0

    port = pick_port(args.port)
    if port != args.port:
        print(f"Порт {args.port} занят другим приложением — запускаю на {port}.")
        print("Прогресс будет привязан к этому адресу; для стабильного origin освободите порт.")
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), QuietHandler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()

    url = f"http://127.0.0.1:{port}/{GAME_PAGE}"
    print("Солнечная Оборона: Затмение")
    print(f"Локальный адрес: {url}")
    print("Закройте это окно или нажмите Ctrl+C, чтобы остановить сервер.")

    if not args.no_browser:
        mode = open_game(url, app_mode=not args.browser)
        if mode == "app":
            print("Игра открыта в отдельном окне приложения.")
        else:
            print("Игра открыта в браузере. Для отдельного окна установите Chrome или Edge.")

    try:
        while True:
            threading.Event().wait(1)
    except KeyboardInterrupt:
        print("\nСервер остановлен.")
    finally:
        server.shutdown()
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
