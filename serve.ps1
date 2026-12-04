param([int]$Port = 5173)
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()
Write-Output "Serving $root on http://127.0.0.1:$Port/"
while ($listener.IsListening) {
  try {
    $ctx = $listener.GetContext()
  } catch { break }
  $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart('/'))
  if ([string]::IsNullOrWhiteSpace($rel)) { $rel = 'solar-defense.html' }
  $path = Join-Path $root $rel
  try {
    if (Test-Path -LiteralPath $path -PathType Leaf) {
      $bytes = [System.IO.File]::ReadAllBytes($path)
      switch ([System.IO.Path]::GetExtension($path).ToLower()) {
        '.html' { $ctx.Response.ContentType = 'text/html; charset=utf-8' }
        '.js'   { $ctx.Response.ContentType = 'text/javascript; charset=utf-8' }
        '.css'  { $ctx.Response.ContentType = 'text/css; charset=utf-8' }
        '.png'  { $ctx.Response.ContentType = 'image/png' }
        '.jpg'  { $ctx.Response.ContentType = 'image/jpeg' }
        '.jpeg' { $ctx.Response.ContentType = 'image/jpeg' }
        '.mp4'  { $ctx.Response.ContentType = 'video/mp4' }
        '.ttf'  { $ctx.Response.ContentType = 'font/ttf' }
        '.svg'  { $ctx.Response.ContentType = 'image/svg+xml' }
        '.json' { $ctx.Response.ContentType = 'application/json; charset=utf-8' }
        '.webmanifest' { $ctx.Response.ContentType = 'application/manifest+json; charset=utf-8' }
        '.ico'  { $ctx.Response.ContentType = 'image/x-icon' }
        '.txt'  { $ctx.Response.ContentType = 'text/plain; charset=utf-8' }
        '.md'   { $ctx.Response.ContentType = 'text/plain; charset=utf-8' }
        default { $ctx.Response.ContentType = 'application/octet-stream' }
      }
      $ctx.Response.ContentLength64 = $bytes.Length
      $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    } else {
      $ctx.Response.StatusCode = 404
      $msg = [Text.Encoding]::UTF8.GetBytes('Not found')
      $ctx.Response.OutputStream.Write($msg, 0, $msg.Length)
    }
  } catch {
    try { $ctx.Response.StatusCode = 500 } catch {}
  } finally {
    try { $ctx.Response.OutputStream.Close() } catch {}
  }
}
