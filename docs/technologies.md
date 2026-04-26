# Tecnologías usadas — guía de estudio

## WireGuard

**Qué es:** Protocolo VPN moderno, minimalista y de alto rendimiento. Está integrado en el kernel de Linux desde 5.6 y disponible como driver en Windows/macOS/iOS/Android.

**Por qué es mejor que OpenVPN/IPsec:**
- Código mucho más pequeño (~4000 líneas vs ~100k de OpenVPN) → menos superficie de ataque
- Más rápido: usa ChaCha20 para cifrado, Poly1305 para autenticación, Curve25519 para intercambio de claves
- Conexión casi instantánea (no negocia parámetros, los fija)
- Sin estado de sesión persistente — si un peer desaparece, simplemente no hay handshake

**Conceptos clave:**
- **Interface:** adaptador de red virtual (`wg0`)
- **Peer:** cualquier nodo en la VPN (PC, móvil, servidor)
- **AllowedIPs:** tabla de rutas — solo ese tráfico va por el túnel
- **Endpoint:** IP pública + puerto del servidor (solo lo necesita el cliente)
- **PersistentKeepalive:** mantiene el túnel vivo a través de NAT (necesario en móviles)
- **PresharedKey:** capa extra de seguridad post-quantum sobre Curve25519

**Archivos de configuración:** texto plano en formato INI (`.conf`)

**Recursos para estudiar:**
- https://www.wireguard.com/papers/wireguard.pdf (paper original)
- https://www.wireguard.com/quickstart/

---

## WSL2 (Windows Subsystem for Linux 2)

**Qué es:** Una VM Linux ligera integrada en Windows, con kernel Linux real (no emulación). Permite correr binarios Linux nativos en Windows.

**Diferencia WSL1 vs WSL2:**
- WSL1: traducción de syscalls Linux → Windows (sin kernel Linux real)
- WSL2: VM Hyper-V con kernel Linux completo → mejor compatibilidad, mayor rendimiento en I/O Linux

**Cómo funciona la red en WSL2:**
- WSL2 tiene su propia interfaz de red (`eth0` interna, NAT hacia Windows)
- Windows crea un adaptador virtual `vEthernet (WSL)` para comunicarse con WSL2
- Los puertos que escucha WSL2 se proxean automáticamente a `localhost` en Windows
- Las interfaces de red de Windows (como `wg0`) NO son visibles desde WSL2 por defecto

**Comandos útiles:**
```bash
wsl --list --verbose          # Ver distros instaladas
wsl -d Ubuntu24               # Entrar a la distro
wsl --shutdown                # Apagar todas las distros
wsl --import <name> <path> <tar>  # Importar distro desde archivo
wsl --export <name> <tar>     # Exportar distro a archivo
```

---

## Docker

**Qué es:** Plataforma de contenedores. Un contenedor es un proceso Linux aislado con su propio sistema de archivos, red y namespaces — más ligero que una VM.

**Conceptos clave:**
- **Imagen:** plantilla inmutable (como un SO + app empaquetados)
- **Contenedor:** instancia en ejecución de una imagen
- **Volumen / bind mount:** directorio del host montado dentro del contenedor → los datos persisten si el contenedor se borra
- **Docker Compose:** herramienta para definir y gestionar multi-contenedores con un archivo YAML

**Por qué Docker facilita la migración a Raspberry Pi:**
El contenedor es idéntico en x86 (PC) y ARM64 (Pi) si la imagen tiene soporte multi-arch. Los volúmenes (datos) son simples directorios — al copiarlos la Pi tiene exactamente el mismo estado.

**Comandos útiles:**
```bash
docker compose up -d          # Arrancar en background
docker compose down           # Parar y eliminar contenedores
docker compose ps             # Estado de los servicios
docker compose logs -f        # Logs en tiempo real
docker compose pull           # Actualizar imágenes
docker build -t nombre .      # Construir imagen desde Dockerfile
docker exec -it termix bash   # Shell dentro de un contenedor
```

---

## Termix

**Qué es:** Plataforma web de gestión de servidores autohospedada. Alternativa open-source a Termius (que es de pago para sync entre dispositivos).

**Stack tecnológico:**
- Frontend: React + TypeScript + Vite
- Backend: Node.js + Express + TypeScript
- Base de datos: SQLite (via `better-sqlite3`)
- Protocolo SSH: librería `ssh2` de Node.js
- Soporte RDP/VNC: Apache Guacamole (servidor Java de proxying de protocolos remotos)
- Apps móviles: React Native

**Funcionalidades:**
- Gestión de hosts SSH/RDP/VNC
- Terminal web en el navegador
- Gestor de credenciales cifradas (claves SSH, contraseñas)
- SFTP (transferencia de archivos)
- Sync de configuración entre dispositivos vía servidor propio
- Tunneling SSH (port forwarding)
- Soporte jump hosts

**Repo:** https://github.com/Termix-SSH/Termix

---

## OpenSSH

**Qué es:** Implementación open-source del protocolo SSH. En Windows viene integrado desde Windows 10 como feature opcional.

**SSH (Secure Shell):** protocolo de red para ejecutar comandos remotos de forma cifrada. Usa criptografía asimétrica para autenticación (par de claves pública/privada).

**Flujo de autenticación por clave:**
1. Cliente propone su clave pública al servidor
2. Servidor comprueba que está en `authorized_keys`
3. Servidor genera un desafío cifrado con la clave pública
4. Solo quien tiene la clave privada puede descifrarlo y responder
5. Conexión establecida — nunca viaja la contraseña por la red

**Archivos importantes en Windows:**
- `C:\ProgramData\ssh\sshd_config` — configuración del servidor
- `C:\ProgramData\ssh\administrators_authorized_keys` — claves para usuarios administradores
- `C:\Users\<user>\.ssh\authorized_keys` — claves para usuarios normales

**Por qué `administrators_authorized_keys` y no `.ssh\authorized_keys`:**
OpenSSH en Windows tiene una directiva especial para admins como medida de seguridad — un admin no puede escribir en su propio `authorized_keys` para escalar privilegios; el archivo de admins solo puede ser editado por SYSTEM o Administrators.

**Tipo de clave usado:** Ed25519
- Basado en curvas elípticas (Edwards curve)
- Más seguro y rápido que RSA
- Clave privada de solo 32 bytes vs 2048+ bits de RSA

---

## netsh interface portproxy

**Qué es:** Herramienta nativa de Windows para redirigir tráfico TCP de una IP:puerto a otro IP:puerto. Similar a un mini reverse-proxy integrado en el SO.

**Por qué fue necesario:**
WSL2 tiene su propia pila de red. Docker dentro de WSL2 escucha en `0.0.0.0:8080` del namespace de red de WSL2. Windows proxea `localhost:8080 → WSL2`, pero el adaptador WireGuard (`10.8.0.1`) es un adaptador de red distinto de Windows — el tráfico que llega ahí no llega a `localhost` automáticamente.

**Comando usado:**
```powershell
netsh interface portproxy add v4tov4 `
    listenaddress=10.8.0.1 listenport=8080 `
    connectaddress=127.0.0.1 connectport=8080
```

**Ver reglas activas:**
```powershell
netsh interface portproxy show all
```

---

## Curva25519 y criptografía de WireGuard

Para profundizar en la criptografía usada:

| Uso | Algoritmo | Para qué |
|---|---|---|
| Intercambio de claves | Curve25519 (ECDH) | Acordar clave de sesión sin enviarla |
| Cifrado de datos | ChaCha20 | Cifrar el tráfico del túnel |
| Autenticación de mensajes | Poly1305 (MAC) | Verificar integridad |
| Hash | BLAKE2s | Derivación de claves |
| Clave preshared | Opcional, simétrica | Protección post-quantum extra |

La combinación ChaCha20-Poly1305 es más eficiente que AES-GCM en dispositivos sin aceleración hardware AES (como muchos móviles ARM).
