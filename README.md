# 🛡️ OpenVPN Personal Server — Instalación y Gestión de Clientes

Este repositorio contiene dos scripts Bash para desplegar y administrar un **servidor VPN personal con OpenVPN** en Linux:

* `openvpn_setup.sh`: instala y configura el **servidor OpenVPN**, crea la **PKI** (CA, servidor, `ta.key`), habilita el servicio y genera un **cliente inicial** (perfil `.ovpn` con certificados embebidos).
* `add_openvpn_client.sh`: genera **nuevos clientes** adicionales a partir de una instalación existente, creando su `.ovpn` listo para importar.

> ✅ Pensado para Ubuntu 24.04/22.04 (funciona en Debian recientes con mínimos ajustes). Requiere privilegios `root` o `sudo`.

---

## 📋 Requisitos previos

* VPS/servidor Linux con acceso `ssh` y permisos de administrador.
* Puerto **1194/UDP** accesible desde Internet (ajusta si cambias protocolo/puerto).
* IP pública fija o, si usas DNS, un registro apuntando a tu servidor.
* Cortafuegos/seguridad del proveedor (AWS/GCP/Hetzner…) **permitiendo 1194/UDP**.

---

## 🚀 Despliegue rápido (Quick Start)

1. **Clona el repositorio** y entra en la carpeta:

```bash
git clone https://github.com/phneutro73/VPN-Personal.git
cd VPN-Personal
```

2. **Ejecuta el instalador**:

```bash
sudo bash openvpn_setup.sh
```

El script:

* Instala **OpenVPN** y **Easy-RSA**.
* Crea la **autoridad certificadora (CA)** y certificados (servidor/cliente inicial).
* Genera `ta.key` y configura `tls-auth`/`key-direction 1`.
* Crea la configuración del servidor (por defecto **UDP/1194**, interfaz `tun`, red `10.8.0.0/24`).
* Habilita y arranca el servicio `openvpn-server@server`.
* Genera un perfil **cliente inicial** (p. ej. `client1.ovpn`) con **certificados/clave/CA/ta embebidos**.

Al finalizar verás la ruta del `.ovpn` (normalmente en **`/root/`**). Descárgalo de forma segura y **no lo compartas públicamente**.

---

## 👥 Añadir nuevos clientes

Para crear un perfil adicional:

```bash
sudo bash add_openvpn_client.sh nombre_cliente
```

Genera `nombre_cliente.ovpn` (en **`/root/`**) listo para importar en OpenVPN Connect (Windows/macOS/iOS/Android) o NetworkManager (Linux).

> Consejo: usa nombres significativos (p. ej. `alice-laptop`, `bob-phone`) para poder revocar o auditar más fácilmente.

---

## 🧠 ¿Qué hacen exactamente los scripts?

### `openvpn_setup.sh`

1. **Instalación de paquetes**: OpenVPN + Easy-RSA.
2. **PKI**: inicializa `easy-rsa`, genera CA, certificados y claves del servidor/cliente, y `ta.key`.
3. **Servidor**: crea la configuración en `/etc/openvpn/server/` (por defecto `server.conf` o equivalente según distro):

   * `proto udp`, `port 1194`, `dev tun`
   * Red `10.8.0.0/24`
   * `tls-auth ta.key 0` y `key-direction 1`
   * Parámetros seguros por defecto
4. **Sistema**: habilita el servicio `systemd` y lo arranca.
5. **Cliente inicial**: construye un `.ovpn` **inline** con:

   ```ovpn
   <ca>...</ca>
   <cert>...</cert>
   <key>...</key>
   <tls-auth>...</tls-auth>
   key-direction 1
   ```

   evitando tener que distribuir archivos por separado.

### `add_openvpn_client.sh`

1. Valida el **nombre de cliente**.
2. Usa la PKI existente en **`/etc/openvpn/easy-rsa`**.
3. Emite el certificado/clave del cliente y **genera el `.ovpn` inline**.
4. Deja salida en **`/root/nombre_cliente.ovpn`**.

---

## 🔧 Verificación y estado

* Ver el estado del servicio:

  ```bash
  sudo systemctl status openvpn-server@server
  sudo journalctl -u openvpn-server@server -f
  ```
* Comprobar que el puerto está escuchando:

  ```bash
  sudo ss -lunp | grep 1194
  ```

---

## 🌐 Reglas de red y cortafuegos

* **UFW** (si lo usas):

  ```bash
  sudo ufw allow 1194/udp
  sudo ufw reload
  ```
* **IP forwarding** (si tu entorno no lo habilita automáticamente):

  ```bash
  sudo sed -i 's/^#\?net.ipv4.ip_forward.*/net.ipv4.ip_forward=1/' /etc/sysctl.conf
  sudo sysctl -p
  ```
* **NAT** (iptables/nftables): el script intenta configurarlo; si usas reglas personalizadas, asegúrate de hacer MASQUERADE desde `10.8.0.0/24` hacia la interfaz WAN.

---

## 📲 Importar el perfil `.ovpn`

* **Windows/macOS**: [OpenVPN Connect](https://openvpn.net/client/) → Import Profile → selecciona el `.ovpn`.
* **Linux (NetworkManager)**:

  ```bash
  nmcli connection import type openvpn file /ruta/al/cliente.ovpn
  nmcli connection up <nombre>
  ```
* **Android/iOS**: App OpenVPN Connect → Import → selección del archivo.

---

## 🔒 Seguridad y buenas prácticas

* **Protege** los `.ovpn`: contienen claves privadas.
* No extraigas ni distribuyas la **CA privada** (`ca.key`) fuera del servidor.
* Crea un `.ovpn` **por dispositivo**. Si pierdes un dispositivo, revoca ese certificado (ver nota de revocación más abajo).
* Considera **rotación periódica** de perfiles y uso de **contraseñas del SO**/biometría en dispositivos móviles.
* Mantén tu servidor al día con actualizaciones de seguridad.

---

## ❗️Revocación de clientes (nota)

Estos scripts **no incluyen** (a día de hoy) un flujo de **revocación**. Para revocar manualmente con Easy-RSA:

```bash
cd /etc/openvpn/easy-rsa
sudo ./easyrsa revoke NOMBRE_CLIENTE
sudo ./easyrsa gen-crl
sudo cp pki/crl.pem /etc/openvpn/crl.pem
# Asegúrate de tener en server.conf:
# crl-verify /etc/openvpn/crl.pem
sudo systemctl restart openvpn-server@server
```

---

## 🧪 Pruebas y conectividad

* **Ping interno**:

  ```bash
  ping 10.8.0.1
  ```
* **Ruta por defecto/DNS** (si has configurado redirección de todo el tráfico):

  * Comprueba tu IP pública antes y después de conectar (`curl ifconfig.me`).
  * Verifica que la resolución DNS funciona y que no hay fugas (DNS leak tests).

---

## 🐛 Solución de problemas

* **El cliente no conecta**:

  * Verifica que el **puerto 1194/UDP** está abierto (servidor y proveedor).
  * Asegúrate de no tener un **Doble NAT** que bloquee UDP.
  * Mira los logs del servidor (`journalctl -u openvpn-server@server -f`).
* **No hay Internet al conectar**:

  * Comprueba **IP forwarding** y **NAT** en el servidor.
  * Revisa que el `server.conf` tenga las directivas de `push` adecuadas (DNS, rutas).
* **Timeout** desde redes móviles/empresariales:

  * Prueba **TCP/443** como alternativa (requeriría modificar `proto/port` en servidor y clientes).

---

## ⚙️ Variables por defecto (orientativas)

Los scripts usan valores típicos:

* **Proto/puerto**: `udp` / `1194`
* **Interfaz**: `tun`
* **Red VPN**: `10.8.0.0/24`
* **Rutas/Directivas**: incluyen `tls-auth` con `key-direction 1` y perfiles `.ovpn` con bloques `<ca>`, `<cert>`, `<key>`, `<tls-auth>` embebidos.

> Si deseas personalizar (puerto, protocolo, red, DNS, etc.), edita los scripts antes de ejecutarlos o ajusta `server.conf` después de la instalación.

---

## 🧾 Licencia

Este proyecto se publica bajo licencia **MIT**. Úsalo, modifícalo y distribúyelo bajo tu propia responsabilidad.
