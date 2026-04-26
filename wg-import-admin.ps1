# Importa el tunnel WireGuard en Windows
# REQUIERE ejecutar como Administrador (clic derecho → "Ejecutar como administrador")

$configPath = "D:\selfhosted\wg-configs\wg0.conf"

if (-not (Test-Path $configPath)) {
    Write-Host "ERROR: No se encuentra $configPath" -ForegroundColor Red
    exit 1
}

Write-Host "Importando tunnel WireGuard desde $configPath ..." -ForegroundColor Cyan

# Instala el tunnel como servicio de Windows
& "C:\Program Files\WireGuard\wireguard.exe" /installtunnelservice $configPath

if ($LASTEXITCODE -eq 0) {
    Write-Host "Tunnel wg0 instalado y arrancado." -ForegroundColor Green
    Write-Host "Gestiona el tunnel desde la app WireGuard en la bandeja del sistema." -ForegroundColor Yellow
} else {
    Write-Host "Error al instalar tunnel (codigo: $LASTEXITCODE)" -ForegroundColor Red
    Write-Host "Abre la app WireGuard manualmente e importa: $configPath" -ForegroundColor Yellow
}
