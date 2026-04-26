# Para el stack selfhosted

Write-Host "Parando Termix..." -ForegroundColor Yellow
wsl -d Ubuntu24 -- bash -c "cd /mnt/d/selfhosted && docker compose down"

# Elimina el port proxy
netsh interface portproxy delete v4tov4 listenaddress=10.8.0.1 listenport=8080 2>$null

Write-Host "Stack parado." -ForegroundColor Green
