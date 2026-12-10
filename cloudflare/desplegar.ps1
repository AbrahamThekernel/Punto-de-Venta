<#
Publica la API del punto de venta en Cloudflare Workers + D1.

Uso (desde esta carpeta):
  powershell -ExecutionPolicy Bypass -File .\desplegar.ps1

Hace todo lo necesario:
  1. Inicia sesión en Cloudflare (abre el navegador).
  2. Crea la base D1 si no existe y anota su database_id.
  3. Escribe el database_id en wrangler.jsonc.
  4. Publica el Worker.
  5. Prueba el flujo completo contra la URL publicada.

Al final imprime la URL de la API y el comando para compilar el APK.
#>
param(
  [string]$ContrasenaDemo = "demo123"
)

$ErrorActionPreference = 'Continue'
Push-Location $PSScriptRoot

function Ejecutar([string]$comando) {
  $texto = (& cmd /c "$comando 2>&1" | Out-String)
  return @($texto, $LASTEXITCODE)
}

try {
  Write-Host ''
  Write-Host '== 1/5  Sesion de Cloudflare ==' -ForegroundColor Cyan
  $salida, $codigo = Ejecutar 'npx wrangler whoami'
  if ($codigo -ne 0 -or $salida -match 'not authenticated|no autenticado') {
    Write-Host 'Se abrira el navegador para autorizar a Wrangler...'
    npx wrangler login
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo iniciar sesion en Cloudflare.' }
  } else {
    Write-Host 'Sesion activa.'
  }

  Write-Host ''
  Write-Host '== 2/5  Base de datos D1 ==' -ForegroundColor Cyan
  $salida, $codigo = Ejecutar 'npx wrangler d1 create punto-venta-db'
  $idBase = ([regex]::Match($salida, 'database_id"?\s*[:=]\s*"?([0-9a-fA-F-]{36})')).Groups[1].Value
  if (-not $idBase) {
    if ($salida -match 'already exists|ya existe') {
      Write-Host 'La base ya existia; se busca su identificador...'
    } else {
      Write-Host $salida
    }
    $lista, $codigoLista = Ejecutar 'npx wrangler d1 list --json'
    $inicio = $lista.IndexOf('[')
    $fin = $lista.LastIndexOf(']')
    if ($inicio -ge 0 -and $fin -gt $inicio) {
      try {
        $bases = $lista.Substring($inicio, $fin - $inicio + 1) | ConvertFrom-Json
        $base = $bases | Where-Object { $_.name -eq 'punto-venta-db' } | Select-Object -First 1
        if ($base) {
          $idBase = if ($base.uuid) { $base.uuid } else { $base.database_id }
        }
      } catch {
        Write-Host 'No se pudo interpretar la lista de bases.' -ForegroundColor Yellow
      }
    }
  }
  if (-not $idBase) {
    throw 'No se encontro el database_id. Ejecuta "npx wrangler d1 create punto-venta-db" y copia el valor en wrangler.jsonc.'
  }
  Write-Host "database_id: $idBase"

  Write-Host ''
  Write-Host '== 3/5  Configuracion ==' -ForegroundColor Cyan
  $config = Get-Content -LiteralPath 'wrangler.jsonc' -Raw
  $config = [regex]::Replace($config, '"database_id"\s*:\s*"[^"]*"', ('"database_id": "' + $idBase + '"'))
  Set-Content -LiteralPath 'wrangler.jsonc' -Value $config -NoNewline
  Write-Host 'wrangler.jsonc actualizado.'

  Write-Host ''
  Write-Host '== 4/5  Publicacion ==' -ForegroundColor Cyan
  $salida, $codigo = Ejecutar 'npx wrangler deploy'
  Write-Host $salida
  if ($codigo -ne 0) { throw 'La publicacion fallo. Revisa el mensaje anterior.' }
  $url = ([regex]::Match($salida, 'https://[A-Za-z0-9.-]+\.workers\.dev')).Value
  if (-not $url) {
    throw 'No se pudo leer la URL publicada. Ejecuta "npx wrangler deploy" y copia la URL que aparece.'
  }
  $urlApi = "$url/api"
  Set-Content -LiteralPath 'url.txt' -Value $urlApi -NoNewline
  Write-Host "API publicada en: $urlApi" -ForegroundColor Green

  Write-Host ''
  Write-Host '== 5/5  Prueba de humo ==' -ForegroundColor Cyan
  $env:DEMO_PASSWORD = $ContrasenaDemo
  node pruebas.mjs $urlApi
  $pruebaOk = ($LASTEXITCODE -eq 0)

  Write-Host ''
  Write-Host '============================================================' -ForegroundColor Green
  Write-Host ' LISTO. URL de la API:' -ForegroundColor Green
  Write-Host "   $urlApi" -ForegroundColor White
  Write-Host ''
  Write-Host ' Compila el APK apuntando a esa API:' -ForegroundColor Green
  Write-Host "   flutter build apk --release --dart-define=API_URL=$urlApi" -ForegroundColor White
  Write-Host ''
  Write-Host ' Guarda esa URL: hay que ponerla en api_service.dart, en la receta' -ForegroundColor Gray
  Write-Host ' de F-Droid y en la documentacion antes de publicar el APK.' -ForegroundColor Gray
  Write-Host '============================================================' -ForegroundColor Green
  if (-not $pruebaOk) {
    Write-Host ''
    Write-Host 'Aviso: alguna prueba fallo. Revisa la salida anterior.' -ForegroundColor Yellow
  }
} catch {
  Write-Host ''
  Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
} finally {
  Pop-Location
}
