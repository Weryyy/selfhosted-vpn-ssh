# selfhosted-vpn-ssh

Reemplazo 100% autohospedado de **Tailscale + Termius** — sin cuotas, sin dependencias de terceros, portable a Raspberry Pi.

## Qué hace

- **VPN propia** con WireGuard: conecta el móvil al PC desde cualquier red (WiFi, 4G/5G)
- **SSH desde el móvil** via Termix: terminal completa, gestión de hosts y credenciales, sync entre dispositivos
- **Todo en D:** sin tocar C: (restricción de espacio)
- **Migrable a Raspberry Pi** copiando un directorio y cambiando el port-forward del router

## Stack

| Componente | Tecnología | Dónde corre |
|---|---|---|
| VPN | WireGuard for Windows | Windows nativo |
| SSH manager | Termix (web + apps nativas) | Docker en WSL2 |
| Linux runtime | Ubuntu 24.04 en WSL2 | D:\wsl\ubuntu |
| Base de datos | SQLite (dentro de Termix) | D:\selfhosted\termix\data |
| SSH server | OpenSSH Server (Windows) | Windows nativo |

## Documentación

- [`docs/architecture.md`](docs/architecture.md) — diagrama y explicación del diseño
- [`docs/technologies.md`](docs/technologies.md) — guía de estudio de cada tecnología usada
- [`docs/troubleshooting.md`](docs/troubleshooting.md) — errores reales encontrados y sus soluciones

## Instalación desde cero

### Prerequisitos

- Windows 10/11 con WSL2 disponible
- Docker CLI instalado (o Docker Desktop)
- Node.js (para generar QR codes)
- WireGuard for Windows: `winget install WireGuard.WireGuard`

### 1. Clonar y configurar

```bash
git clone https://github.com/Weryyy/selfhosted-vpn-ssh D:\selfhosted
cd D:\selfhosted
cp .env.example .env
# Edita .env con tu IP pública
```

### 2. Instalar Ubuntu 24.04 en WSL2 (en D:)

```bash
# Descarga el rootfs
curl -L "https://cloud-images.ubuntu.com/wsl/releases/24.04/current/ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz" -o D:\wsl\ubuntu.tar.gz

# Importa en D: (no en C:)
wsl --import Ubuntu24 D:\wsl\ubuntu D:\wsl\ubuntu.tar.gz --version 2
```

### 3. Instalar Docker Engine en WSL2

```bash
wsl -d Ubuntu24 -- bash -c "
  apt-get update && apt-get install -y ca-certificates curl &&
  install -m 0755 -d /etc/apt/keyrings &&
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc &&
  echo 'deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable' > /etc/apt/sources.list.d/docker.list &&
  apt-get update && apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
"

# Configurar arranque automático de dockerd
wsl -d Ubuntu24 -- bash -c "echo '[boot]\ncommand = dockerd > /tmp/dockerd.log 2>&1 &' > /etc/wsl.conf"
```

### 4. Construir y arrancar Termix

```bash
git clone --depth=1 https://github.com/Termix-SSH/Termix D:\selfhosted\termix-app
wsl -d Ubuntu24 -- bash -c "cd /mnt/d/selfhosted/termix-app && docker build -f docker/Dockerfile -t termix:local ."
wsl -d Ubuntu24 -- bash -c "cd /mnt/d/selfhosted && docker compose up -d"
```

### 5. Configurar WireGuard

```bash
# Generar claves
wg genkey > wg-configs/server_private.key
wg pubkey < wg-configs/server_private.key > wg-configs/server_public.key
wg genkey > wg-configs/mobile_private.key
wg pubkey < wg-configs/mobile_private.key > wg-configs/mobile_public.key
wg genpsk > wg-configs/preshared.key

# Crear configs desde los ejemplos
# Rellena wg-configs/wg0.conf y wg-configs/mobile.conf con las claves generadas
```

Importa `wg-configs/wg0.conf` en la app WireGuard for Windows (requiere admin).

### 6. Port-forward en el router

Crear regla: **UDP 51820 → IP local del PC**

### 7. Configurar SSH con clave

```powershell
ssh-keygen -t ed25519 -f "D:\selfhosted\wg-configs\ssh_movil" -C "movil"

# Para usuarios administradores de Windows usar esta ruta:
$key = Get-Content "D:\selfhosted\wg-configs\ssh_movil.pub" -Encoding UTF8
$key | Out-File "C:\ProgramData\ssh\administrators_authorized_keys" -Encoding UTF8 -Append
```

### 8. Reglas de firewall y portproxy (como administrador)

```powershell
netsh interface portproxy add v4tov4 listenaddress=10.8.0.1 listenport=8080 connectaddress=127.0.0.1 connectport=8080
netsh advfirewall firewall add rule name="Termix-WG" protocol=TCP dir=in localip=10.8.0.1 localport=8080 action=allow
```

## Uso diario

```powershell
# Arrancar stack
D:\selfhosted\start.ps1

# Parar stack
D:\selfhosted\stop.ps1
```

## Migración a Raspberry Pi

```bash
# En el PC
scp -r D:\selfhosted pi@<IP_PI>:/opt/selfhosted

# En la Pi
cd /opt/selfhosted
sed -i 's|DATA_ROOT=D:/selfhosted|DATA_ROOT=/opt/selfhosted|' .env
docker compose up -d
```

Cambiar port-forward del router de IP del PC a IP de la Pi. Los clientes móviles no necesitan reconfiguración.

## Estructura de archivos

```
D:\selfhosted\
├─ docker-compose.yml          ← stack Docker
├─ .env                        ← config (no en git)
├─ .env.example                ← plantilla de config
├─ start.ps1                   ← arranca todo
├─ stop.ps1                    ← para todo
├─ wg-import-admin.ps1         ← importa tunnel WG (admin)
├─ docs\
│   ├─ architecture.md         ← diagrama y diseño
│   ├─ technologies.md         ← guía de estudio
│   └─ troubleshooting.md      ← errores y soluciones
├─ wg-configs\
│   ├─ wg0.conf.example        ← plantilla servidor
│   └─ mobile.conf.example     ← plantilla móvil
├─ termix\data\                ← base de datos Termix (no en git)
└─ wg-easy\                    ← datos WireGuard (no en git)
```

## Mejoras pendientes / posibles

- [ ] Script de arranque automático con Windows (Task Scheduler)
- [ ] DuckDNS para IP dinámica — cliente en PowerShell con tarea programada
- [ ] Segundo peer WireGuard para un portátil u otro dispositivo
- [ ] Backup automático de `termix/data/` a una ubicación externa
- [ ] HTTPS para Termix con certificado self-signed (o Let's Encrypt si tienes dominio)
- [ ] Alertas cuando el tunnel WireGuard se desconecta
