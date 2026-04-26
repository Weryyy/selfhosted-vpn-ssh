# Arranca el stack selfhosted: Docker Compose en WSL2 + WireGuard
# Ejecutar normalmente (no necesita admin)

Write-Host "Iniciando WSL2 + Docker..." -ForegroundColor Cyan

# Arranca WSL2 (si estaba apagado, /etc/wsl.conf lanza dockerd automáticamente)
wsl -d Ubuntu24 -- bash -c "sleep 2 && docker info > /dev/null 2>&1 || (dockerd > /tmp/dockerd.log 2>&1 &) && sleep 2"

# Levanta Termix en Docker
Write-Host "Levantando Termix..." -ForegroundColor Cyan
wsl -d Ubuntu24 -- bash -c "cd /mnt/d/selfhosted && docker compose up -d"

# Port proxy: reenvía tráfico WireGuard (10.8.0.1:8080) → WSL2 Docker (127.0.0.1:8080)
Write-Host "Configurando port proxy VPN → Termix..." -ForegroundColor Cyan
netsh interface portproxy add v4tov4 `
    listenaddress=10.8.0.1 listenport=8080 `
    connectaddress=127.0.0.1 connectport=8080 2>$null

Write-Host ""
Write-Host "Stack arriba:" -ForegroundColor Green
Write-Host "  WireGuard: activa el tunnel 'wg0' en la app WireGuard de Windows" -ForegroundColor Yellow
Write-Host "  Termix (LAN):  http://localhost:8080" -ForegroundColor Green
Write-Host "  Termix (VPN):  http://10.8.0.1:8080  (solo si WG está activo)" -ForegroundColor Green
Write-Host ""
wsl -d Ubuntu24 -- bash -c "cd /mnt/d/selfhosted && docker compose ps"
