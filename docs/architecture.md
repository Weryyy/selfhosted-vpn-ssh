# Arquitectura del stack

## Visión general

```
                        INTERNET
                           │
                     Router doméstico
                     port-forward UDP 51820
                           │
              ┌────────────┴────────────┐
              │      PC Windows 11      │   (migrable a Raspberry Pi)
              │                         │
              │  ┌─────────────────┐    │
              │  │  WireGuard      │    │  ← instalado nativamente
              │  │  (wg0: 10.8.0.1)│    │    C:\Program Files\WireGuard
              │  └────────┬────────┘    │
              │           │             │
              │  ┌────────▼────────┐    │
              │  │  WSL2 Ubuntu24  │    │  ← almacenado en D:\wsl\ubuntu
              │  │  ┌───────────┐  │    │
              │  │  │  Docker   │  │    │
              │  │  │  ┌──────┐ │  │    │
              │  │  │  │Termix│ │  │    │  ← puerto 8080
              │  │  │  └──────┘ │  │    │
              │  │  └───────────┘  │    │
              │  └─────────────────┘    │
              │                         │
              │  OpenSSH Server         │  ← puerto 22, auth por clave
              └────────────┬────────────┘
                           │
                    netsh portproxy
                    10.8.0.1:8080 → 127.0.0.1:8080
                           │
                  WireGuard tunnel (UDP/51820)
                           │
              ┌────────────┴────────────┐
              │         MÓVIL           │
              │  ┌──────────────────┐   │
              │  │  WireGuard app   │   │  ← app oficial FOSS
              │  │  (10.8.0.2)      │   │
              │  ├──────────────────┤   │
              │  │  Termix app      │   │  ← app nativa iOS/Android
              │  │  → 10.8.0.1:8080 │   │
              │  └──────────────────┘   │
              └─────────────────────────┘
```

## Flujo de una conexión SSH desde el móvil

1. Móvil activa WireGuard → negocia handshake con PC en `TU_IP:51820`
2. Túnel cifrado establecido — móvil obtiene IP `10.8.0.2`
3. App Termix en móvil contacta `http://10.8.0.1:8080`
4. Windows recibe en `10.8.0.1:8080` → portproxy reenvía a `127.0.0.1:8080`
5. Termix (en Docker/WSL2) gestiona la sesión SSH
6. Termix hace SSH a `10.8.0.1:22` → OpenSSH Server Windows → shell

## Componentes y su función

| Componente | Rol | Dónde corre |
|---|---|---|
| WireGuard for Windows | Servidor VPN, crea interfaz `wg0` | Windows nativo |
| WireGuard app (móvil) | Cliente VPN, crea el túnel | Android / iOS |
| WSL2 Ubuntu24 | Capa Linux para correr Docker | D:\wsl\ubuntu |
| Docker Engine | Runtime de contenedores en Linux | Dentro de WSL2 |
| Termix | SSH manager web + app móvil | Docker container |
| OpenSSH Server | Acepta conexiones SSH al PC | Windows nativo |
| netsh portproxy | Puente de red WG → WSL2 | Windows nativo |

## Por qué este diseño

### WireGuard nativo (no en Docker)
WireGuard en Windows requiere el driver `wintun` que integra el adaptador de red a nivel kernel. Dentro de Docker/WSL2 no se puede crear un adaptador de red visible para Windows. Por eso WireGuard corre nativamente.

### Termix en Docker/WSL2
Termix es una aplicación Node.js con dependencias nativas (`better-sqlite3`). Docker garantiza un entorno Linux reproducible y aislado, y hace que la migración a Raspberry Pi sea trivial (misma imagen, mismos volúmenes).

### portproxy
WSL2 tiene su propia pila de red separada de Windows. El contenedor Docker en WSL2 escucha en `0.0.0.0:8080` dentro del namespace de red de WSL2. Windows proxea automáticamente `localhost:8080 → WSL2:8080`, pero NO proxea `10.8.0.1:8080`. Por eso se añade la regla `netsh interface portproxy` manualmente.

## Puertos abiertos

| Puerto | Protocolo | Exposición | Servicio |
|---|---|---|---|
| 51820 | UDP | Internet (router) | WireGuard VPN |
| 22 | TCP | Solo red WG (10.8.0.x) | OpenSSH Server |
| 8080 | TCP | Solo red WG (10.8.0.x) | Termix |

## Plan de migración a Raspberry Pi

Cuando tengas la Pi, el proceso es:
1. Instalar Pi OS Lite + Docker en la Pi
2. `scp -r D:\selfhosted pi@<IP_PI>:/opt/selfhosted`
3. Editar `.env`: cambiar `DATA_ROOT` a `/opt/selfhosted`
4. `docker compose up -d` en la Pi
5. Cambiar port-forward del router: UDP 51820 → IP de la Pi
6. En el PC: desinstalar el tunnel WG y reinstalarlo como peer (no servidor)

Los peers del móvil no necesitan reconfiguración porque la clave pública del servidor WireGuard viajó con los volúmenes.
