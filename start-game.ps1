# Солнечная Оборона: Затмение — запуск в отдельном окне (Windows).
# Игра всегда открывается через локальный HTTP-сервер: file:// ломает PWA,
# service worker и даёт другой origin для localStorage.
# Основной путь — start-game.py, который сам поднимает/переиспользует сервер
# на фиксированном порту 5173. Без Python используется serve.ps1.

param([switch]$DefaultBrowser)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$game = Join-Path $root 'solar-defense.html'
$port = 5173
$url = "http://127.0.0.1:$port/solar-defense.html"

if (-not (Test-Path -LiteralPath $game)) {
  Write-Host 'Не найден файл solar-defense.html рядом с этим скриптом.'
  exit 1
}

# 1) Основной путь: Python-лаунчер (фиксированный порт + app-режим).
$pythonExe = $null
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCmd) { $pythonCmd = Get-Command py -ErrorAction SilentlyContinue }
if ($pythonCmd) {
  $pythonExe = $pythonCmd.Source
} else {
  $bundled = Join-Path $root 'python\python.exe'
  if (Test-Path -LiteralPath $bundled) { $pythonExe = $bundled }
}
if ($pythonExe) {
  $launcher = Join-Path $root 'start-game.py'
  $launchArgs = @($launcher)
  if ($DefaultBrowser) { $launchArgs += '--browser' }
  & $pythonExe @launchArgs
  exit $LASTEXITCODE
}

# 2) Без Python: serve.ps1 на том же порту и обычный HTTP-адрес.
$serverRunning = $false
try {
  $probe = Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 1 -ErrorAction Stop
  $serverRunning = ($probe.StatusCode -eq 200)
} catch {
  $serverRunning = $false
}
if (-not $serverRunning) {
  $serve = Join-Path $root 'serve.ps1'
  if (Test-Path -LiteralPath $serve) {
    Start-Process -FilePath 'powershell' -WindowStyle Minimized -ArgumentList @(
      '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$serve`"", '-Port', "$port"
    )
    Start-Sleep -Milliseconds 900
  }
}

$candidates = @(
  (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
  (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
  (Join-Path $env:LocalAppData 'Google\Chrome\Application\chrome.exe'),
  (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
  (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
  (Join-Path $env:LocalAppData 'Microsoft\Edge\Application\msedge.exe'),
  (Join-Path $env:ProgramFiles 'BraveSoftware\Brave-Browser\Application\brave.exe'),
  (Join-Path ${env:ProgramFiles(x86)} 'BraveSoftware\Brave-Browser\Application\brave.exe')
)

$browserPath = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1

if (-not $browserPath) {
  foreach ($name in @('chrome', 'msedge', 'chromium', 'brave')) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { $browserPath = $cmd.Source; break }
  }
}

if ($browserPath -and -not $DefaultBrowser) {
  Start-Process -FilePath $browserPath -ArgumentList @("--app=$url", '--window-size=1280,800')
} else {
  Start-Process $url
}
