#!/bin/bash
# Automated OpenVPN installation and configuration script for Ubuntu 24.04
# This script sets up OpenVPN server, generates certificates, configures NAT, and creates a client .ovpn file.

set -e

# Variables
SERVER_NAME="server"
CLIENT_NAME="client1"
VPN_NET="10.8.0.0"
VPN_MASK="255.255.255.0"
VPN_PORT="1194"
VPN_PROTO="udp"
VPN_INTERFACE="tun"
VPN_DIR="/etc/openvpn"
EASYRSA_DIR="/etc/openvpn/easy-rsa"
CLIENT_OVPN="/root/${CLIENT_NAME}.ovpn"

echo "[+] Updating system and installing OpenVPN and Easy-RSA..."
apt update
apt install -y openvpn easy-rsa

echo "[+] Setting up Easy-RSA PKI..."
make-cadir ${EASYRSA_DIR}
cd ${EASYRSA_DIR}
./easyrsa init-pki
echo "[+] Building CA..."
./easyrsa build-ca nopass
echo "[+] Generating server certificate..."
./easyrsa gen-req ${SERVER_NAME} nopass
./easyrsa sign-req server ${SERVER_NAME}
echo "[+] Generating client certificate..."
./easyrsa gen-req ${CLIENT_NAME} nopass
./easyrsa sign-req client ${CLIENT_NAME}
echo "[+] Generating Diffie-Hellman parameters..."
./easyrsa gen-dh
echo "[+] Generating TLS auth key..."
openvpn --genkey --secret ta.key

echo "[+] Copying certificates and keys to OpenVPN directory..."
cp pki/ca.crt pki/issued/${SERVER_NAME}.crt pki/private/${SERVER_NAME}.key pki/dh.pem ta.key ${VPN_DIR}
cp pki/ca.crt pki/issued/${CLIENT_NAME}.crt pki/private/${CLIENT_NAME}.key ta.key /root/

echo "[+] Creating OpenVPN server configuration..."
cat > ${VPN_DIR}/server.conf <<EOF
port ${VPN_PORT}
proto ${VPN_PROTO}
dev ${VPN_INTERFACE}
ca ca.crt
cert ${SERVER_NAME}.crt
key ${SERVER_NAME}.key
dh dh.pem
auth SHA256
tls-auth ta.key 0
cipher AES-256-GCM
persist-key
persist-tun
user nobody
group nogroup
keepalive 10 120
topology subnet
server ${VPN_NET} ${VPN_MASK}
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
push "dhcp-option DNS 8.8.8.8"
verb 3
EOF

echo "[+] Enabling IP forwarding..."
echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf
sysctl -p

echo "[+] Configuring NAT with iptables..."
IP=$(hostname -I | awk '{print $1}')
iptables -t nat -A POSTROUTING -s ${VPN_NET}/${VPN_MASK} -o eth0 -j MASQUERADE
# Save iptables rules
apt install -y iptables-persistent
netfilter-persistent save

echo "[+] Enabling and starting OpenVPN service..."
systemctl enable openvpn@server
systemctl start openvpn@server

echo "[+] Creating client configuration file with embedded certificates..."
cat > ${CLIENT_OVPN} <<EOF
client
dev ${VPN_INTERFACE}
proto ${VPN_PROTO}
remote ${IP} ${VPN_PORT}
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
auth SHA256
cipher AES-256-GCM
verb 3
<ca>
$(cat /root/ca.crt)
</ca>
<cert>
$(cat /root/${CLIENT_NAME}.crt)
</cert>
<key>
$(cat /root/${CLIENT_NAME}.key)
</key>
key-direction 1
<tls-auth>
$(cat /root/ta.key)
</tls-auth>
EOF

echo "[+] OpenVPN setup complete!"
echo "Client configuration file created at: ${CLIENT_OVPN}"
