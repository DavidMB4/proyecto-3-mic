# Levanta los 4 microservicios en ventanas separadas de PowerShell.
# Uso (desde la raiz del proyecto):  .\iniciar_microservicios.ps1
# Requisito: haber creado .venv e instalado requirements.txt (ver README).

$raiz = $PSScriptRoot
$python = Join-Path $raiz ".venv\Scripts\python.exe"

if (-not (Test-Path $python)) {
    Write-Host "No existe .venv. Ejecuta primero:" -ForegroundColor Red
    Write-Host "  python -m venv .venv"
    Write-Host "  .\.venv\Scripts\python.exe -m pip install -r requirements.txt"
    exit 1
}

# El propio catálogo usa CATALOGO_DB y solo inserta los registros faltantes.
$catalogo = Join-Path $raiz "servicios\catalogo"
Push-Location $catalogo
try {
    & $python manage.py migrate -v 0
    if ($LASTEXITCODE -ne 0) { throw "Falló la migración del catálogo." }
    & $python rentas\poblar_catalogo.py
    if ($LASTEXITCODE -ne 0) { throw "Falló la carga inicial del catálogo." }
} finally {
    Pop-Location
}

$servicios = @(
    @{ Nombre = "catalogo (8001)";     Carpeta = "servicios\catalogo";     Comando = "& '$python' manage.py runserver 127.0.0.1:8001" },
    @{ Nombre = "recomendador (8002)"; Carpeta = "servicios\recomendador"; Comando = "& '$python' -m uvicorn main:app --host 127.0.0.1 --port 8002" },
    @{ Nombre = "asistente (8003)";    Carpeta = "servicios\asistente";    Comando = "& '$python' -m uvicorn main:app --host 127.0.0.1 --port 8003" },
    @{ Nombre = "gateway (8000)";      Carpeta = "servicios\gateway";      Comando = "& '$python' -m uvicorn main:app --host 127.0.0.1 --port 8000" }
)

foreach ($s in $servicios) {
    $carpeta = Join-Path $raiz $s.Carpeta
    $titulo = "`$Host.UI.RawUI.WindowTitle = 'MS $($s.Nombre)'"
    Start-Process powershell -WorkingDirectory $carpeta -ArgumentList "-NoExit", "-Command", "$titulo; $($s.Comando)"
    Write-Host "Iniciado: $($s.Nombre)" -ForegroundColor Green
}

Write-Host ""
Write-Host "API Gateway (entrada unica para Flutter): http://127.0.0.1:8000/" -ForegroundColor Cyan
Write-Host "Para el frontend:  cd frontend_flutter; flutter run -d chrome --web-port=3000"
