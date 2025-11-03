#!/bin/bash

# Script para añadir un nuevo cliente a OpenVPN
# Uso: sudo ./add_openvpn_client.sh nombre_cliente

# Validar argumento
if [ -z "$1" ]; then
    echo "Uso: $0 nombre_cliente"
    exit 1
fi

CLIENT="$1"
EASYRSA_DIR="/etc/openvpn/easy-rsa"
OUTPUT_DIR="/root"
SERVER_DIR="/etc/openvpn/server"

# Verificar que Easy-RSA existe
if [ ! -d "$EASYRSA_DIR" ]; then
    echo "Error: Easy-RSA no está instalado en $EASYRSA_DIR"
    exit 1
fi

cd "$EASYRSA_DIR"

# Generar clave y certificado para el cliente
./easyrsa build-client-full "$CLIENT" nopass
if [ $? -ne 0 ]; then
    echo "Error al generar certificados para el cliente"
    exit 1
fi

# Crear archivo .ovpn con certificados embebidos
CA_CERT=$(< "$EASYRSA_DIR/pki/ca.crt")
CLIENT_CERT=$(< "$EASYRSA_DIR/pki/issued/$CLIENT.crt")
CLIENT_KEY=$(< "$EASYRSA_DIR/pki/private/$CLIENT.key")
TA_KEY=$(< "$SERVER_DIR/ta.key")

cat > "$OUTPUT_DIR/$CLIENT.ovpn" <<EOF
client
dev tun
proto udp
remote $(curl -s ifconfig.me) 1194
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
auth SHA256
cipher AES-256-GCM
verb 3
key-direction 1

<ca>
$CA_CERT
</ca>
<cert>
$CLIENT_CERT
</cert>
<key>
$CLIENT_KEY
</key>
<tls-auth>
$TA_KEY
</tls-auth>
EOF

echo "Cliente '$CLIENT' creado exitosamente. Archivo: $OUTPUT_DIR/$CLIENT.ovpn"
