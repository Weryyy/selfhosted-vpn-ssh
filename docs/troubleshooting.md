# Errores encontrados durante la instalación

Registro de todos los problemas reales que surgieron al montar este stack, con causa y solución.

---

## Docker Desktop no arranca

**Síntoma:** `failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine`

**Causa:** Docker Desktop estaba instalado en `D:\Hector\Carpeta docker\` en vez de `C:\Program Files\Docker`. Además, WSL2 no tenía ninguna distribución Linux instalada — Docker Desktop necesita una distribución WSL2 como backend para correr contenedores Linux.

**Solución adoptada:** En lugar de reparar Docker Desktop, se instaló Docker Engine directamente dentro de una distribución WSL2 propia (Ubuntu 24.04 importada en D:). Esto elimina la dependencia de Docker Desktop por completo.

```bash
# Importar Ubuntu 24.04 directamente en D: (sin pasar por C:)
wsl --import Ubuntu24 "D:/wsl/ubuntu" "D:/wsl/ubuntu-noble-wsl.tar.gz" --version 2

# Instalar Docker Engine dentro de WSL2
apt-get install docker-ce docker-ce-cli containerd.io docker-compose-plugin
```

---

## wsl --import falla con "Unrecognized archive format"

**Síntoma:** `bsdtar: Error opening archive: Unrecognized archive format`

**Causa 1:** Se descargó el rootfs desde `cloud-images.ubuntu.com/minimal/` en formato `.tar.xz`. WSL usa `bsdtar` internamente y en esta versión no reconoce `.tar.xz` directamente.

**Causa 2:** La segunda URL intentada (`wsl/releases/24.04/release/`) devolvió una página HTML 404 de solo 286 bytes — curl no falló pero el archivo descargado no era un archivo válido.

**Solución:** Usar la URL correcta del rootfs específico para WSL en formato `.tar.gz`:
```
https://cloud-images.ubuntu.com/wsl/releases/24.04/current/ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz
```

Verificar siempre el archivo antes de importar:
```bash
# Comprueba que el archivo es realmente un gzip y no una página de error
file ubuntu-noble-wsl.tar.gz
# o con 7-Zip:
7z t ubuntu-noble-wsl.tar.gz
```

---

## WSL2 instaló Ubuntu en C: accidentalmente

**Síntoma:** Al ejecutar `wsl --install -d Ubuntu-24.04 --no-launch` en background mientras se hacían otras cosas, Ubuntu se instaló en `C:\Users\Hector\AppData\Local\wsl\` consumiendo espacio en C:.

**Causa:** El comando se ejecutó sin especificar ubicación de destino, y WSL usa C: por defecto.

**Solución:** Verificar ubicaciones en el registro y eliminar la distro de C::
```powershell
# Ver dónde está cada distro
Get-ChildItem "HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss" | ForEach-Object {
    $name = (Get-ItemProperty $_.PSPath).DistributionName
    $path = (Get-ItemProperty $_.PSPath).BasePath
    "$name => $path"
}

# Eliminar la que está en C:
wsl --unregister Ubuntu-24.04
```

---

## Termix no accesible desde el móvil (HTTP timeout)

**Síntoma:** El PC responde HTTP 200 en `localhost:8080` y `10.8.0.1:8080`, pero el móvil con WireGuard activo no puede conectar a `http://10.8.0.1:8080`.

**Causa:** Dos problemas simultáneos:
1. Faltaba la regla `netsh interface portproxy` para reenviar `10.8.0.1:8080 → 127.0.0.1:8080`
2. Faltaba la regla de Windows Firewall permitiendo TCP entrante en `10.8.0.1:8080`

El portproxy se había definido en `start.ps1` pero necesita permisos de administrador para aplicarse. Al ejecutar el script sin admin, las líneas de `netsh` fallaron silenciosamente.

**Solución:** Ejecutar como administrador:
```powershell
netsh interface portproxy add v4tov4 listenaddress=10.8.0.1 listenport=8080 connectaddress=127.0.0.1 connectport=8080
netsh advfirewall firewall add rule name="Termix-WG" protocol=TCP dir=in localip=10.8.0.1 localport=8080 action=allow
```

**Lección:** Los comandos `netsh` siempre requieren administrador. Los scripts que los contengan deben documentarlo claramente o incluir una comprobación:
```powershell
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")) {
    Write-Error "Este script requiere permisos de administrador"
    exit 1
}
```

---

## Termix — imagen Docker no disponible en registry

**Síntoma:** `docker pull ghcr.io/termix-ssh/termix:latest` → `Error: denied`

**Causa:** Termix no publica imágenes en ningún registry público. Solo distribuyen el código fuente y un `Dockerfile` para construir localmente.

**Solución:** Construir la imagen desde el código fuente clonado:
```bash
git clone --depth=1 https://github.com/Termix-SSH/Termix termix-app
docker build -f termix-app/docker/Dockerfile -t termix:local termix-app/
```

El build tarda ~3-5 minutos la primera vez (compila dependencias nativas con node-gyp).

---

## SSH — autenticación por clave rechazada

**Síntoma:** `All configured authentication methods failed`

**Causa 1 — archivo authorized_keys en la ubicación equivocada:**
OpenSSH en Windows tiene una directiva especial para usuarios administradores. Si el usuario es admin (como `Hector`), SSH ignora `C:\Users\Hector\.ssh\authorized_keys` y busca en `C:\ProgramData\ssh\administrators_authorized_keys`.

Esto está en `sshd_config`:
```
Match Group administrators
    AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys
```

**Causa 2 — encoding UTF-16 en el archivo authorized_keys:**
Al usar `>>` en PowerShell para añadir la clave al archivo, PowerShell escribe en UTF-16LE por defecto. OpenSSH espera UTF-8. El resultado es que la clave aparece con espacios entre cada carácter y SSH no puede parsearla.

**Solución:** Escribir en el archivo correcto con encoding correcto:
```powershell
# CORRECTO: Out-File con -Encoding UTF8 y en la ruta de admins
$key = Get-Content "D:\selfhosted\wg-configs\ssh_movil.pub" -Encoding UTF8
$key | Out-File "C:\ProgramData\ssh\administrators_authorized_keys" -Encoding UTF8 -Append
```

**Nunca usar:**
```powershell
cat "archivo.pub" >> "authorized_keys"   # PowerShell escribe UTF-16
echo "clave" >> "authorized_keys"        # Mismo problema
```

---

## ssh-keygen falla con "option requires an argument -- N"

**Síntoma:** Al ejecutar `ssh-keygen -t ed25519 -f ruta -N ""` en PowerShell, error de argumento.

**Causa:** PowerShell en Windows no pasa correctamente las cadenas vacías `""` como argumento a herramientas nativas. El argumento `-N ""` se interpreta como `-N` sin valor.

**Solución:** Omitir el flag `-N` y pulsar Enter cuando pida la passphrase:
```powershell
ssh-keygen -t ed25519 -f "D:\selfhosted\wg-configs\ssh_movil" -C "movil"
# Pulsar Enter dos veces cuando pida passphrase
```

---

## Termix — campo Host con IP:puerto como hostname

**Síntoma:** `getaddrinfo ENOTFOUND 10.8.0.1:22`

**Causa:** Se introdujo `10.8.0.1:22` en el campo Host de Termix en lugar de `10.8.0.1` con el puerto `22` en su campo separado. Termix intenta resolver `10.8.0.1:22` como nombre DNS, que obviamente falla.

**Solución:** Separar siempre host y puerto:
- Host: `10.8.0.1`
- Port: `22`
