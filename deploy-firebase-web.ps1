<#
.SYNOPSIS
  Compila Flutter Web en modo Release (base-href "/") y lo despliega en Firebase Hosting (dentifymobile2026).
.EXAMPLE
  .\deploy-firebase-web.ps1
  .\deploy-firebase-web.ps1 -ApiBaseUrl "https://dentify-api-upc.azurewebsites.net/api/" -FirebaseProject "dentifymobile2026"
#>
param(
    [string]$ApiBaseUrl = "https://dentify-api-upc.azurewebsites.net/api/",
    [string]$FirebaseProject = "dentifymobile2026"
)

$ErrorActionPreference = "Stop"

if (-not $ApiBaseUrl.EndsWith("/")) {
    $ApiBaseUrl = "$ApiBaseUrl/"
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue) -and (Test-Path "C:\Users\user\Documents\Programas\flutter\bin")) {
    $env:PATH = "C:\Users\user\Documents\Programas\flutter\bin;" + $env:PATH
}

Write-Host "==> Verificando dependencias y ejecutando pruebas..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "Error en flutter pub get" }

flutter test
if ($LASTEXITCODE -ne 0) { throw "Las pruebas fallaron; se cancela el despliegue." }

Write-Host "==> Compilando Flutter Web Release apuntando a $ApiBaseUrl ..." -ForegroundColor Cyan
flutter build web --release --base-href "/" --dart-define="API_BASE_URL=$ApiBaseUrl"
if ($LASTEXITCODE -ne 0) { throw "Error al compilar Flutter Web Release" }

Write-Host "==> Desplegando en Firebase Hosting ($FirebaseProject)..." -ForegroundColor Cyan
$prev = $ErrorActionPreference
$ErrorActionPreference = "Continue"
firebase deploy --only hosting --project $FirebaseProject
$fbCode = $LASTEXITCODE
$ErrorActionPreference = $prev

if ($fbCode -ne 0) {
    throw "Fallo firebase deploy. Si el token caduco, ejecuta 'firebase login --reauth' y asegurate de haber activado Hosting en Firebase Console para '$FirebaseProject'."
}

Write-Host "==> Web desplegada en https://$FirebaseProject.web.app" -ForegroundColor Green
