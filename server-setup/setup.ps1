# Installs the Looplane server on this computer. Run from the Looplane-Server folder:
#   powershell -ExecutionPolicy Bypass -File setup.ps1
$ErrorActionPreference = "Stop"
$server = Join-Path $PSScriptRoot "server"

Write-Host "Language / Idioma / Język:  1 = English   2 = Español   3 = Polski"
$choice = Read-Host "1-3"
$i = @{ "2" = 1; "3" = 2 }[$choice]
if ($null -eq $i) { $i = 0 }
function Say([string[]]$texts, $color = "Gray") { Write-Host $texts[$i] -ForegroundColor $color }

$missing = @()
$python = Get-Command python -ErrorAction SilentlyContinue
$pythonOk = $false
if ($python) {
    & $python.Source -c "import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)" 2>$null
    $pythonOk = $LASTEXITCODE -eq 0
}
if (-not $pythonOk) { $missing += "winget install Python.Python.3.13" }
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) { $missing += "winget install Gyan.FFmpeg" }
if ($missing) {
    Say @("Some programs are missing. Install them, close this window, open a new one and run setup.ps1 again:",
          "Faltan programas. Instálalos, cierra esta ventana, abre una nueva y ejecuta setup.ps1 otra vez:",
          "Brakuje programów. Zainstaluj je, zamknij to okno, otwórz nowe i uruchom setup.ps1 jeszcze raz:") Yellow
    $missing | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Say @("Installing libraries (a few minutes)...", "Instalando bibliotecas (unos minutos)...", "Instaluję biblioteki (kilka minut)...") Cyan
if (-not (Test-Path "$server\venv")) { & $python.Source -m venv "$server\venv" }
& "$server\venv\Scripts\python.exe" -m pip install --quiet -r "$server\requirements.txt"
if ($LASTEXITCODE -ne 0) {
    Say @("Installing the libraries failed (check the internet).", "No se pudieron instalar las bibliotecas (revisa internet).",
          "Instalacja bibliotek się nie udała (sprawdź internet).") Red
    exit 1
}

New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot "dist") | Out-Null
& "$server\install_autostart.ps1" -StartNow 6>$null
Write-Host ""
Say @("Done. The server is running and will start by itself after you sign in.",
      "Listo. El servidor está en marcha y se iniciará solo al iniciar sesión.",
      "Gotowe. Serwer działa i będzie startował sam po zalogowaniu.") Green
Say @("If Windows Firewall asks about pythonw.exe, allow private networks only.",
      "Si el Firewall de Windows pregunta por pythonw.exe, permite solo redes privadas.",
      "Gdy Zapora Windows zapyta o pythonw.exe, zezwól tylko w sieciach prywatnych.")
