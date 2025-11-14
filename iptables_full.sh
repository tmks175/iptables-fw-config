#!/bin/bash
set -e
#
# Declaring variables
IPT="iptables"
IPT6="ip6tables"

# Wan interface
WAN="ens3"
WAN_IP="190.190.160.220"

# Check variables and interface
if [ -z "$WAN" ] || [ -z "$WAN_IP" ]; then
    echo "Error: Specify WAN interface and IP in the variables!"
    exit 1
fi
if ! ip link show "$WAN" >/dev/null 2>&1; then
    echo "Error: Interface $WAN does not exist!"
    exit 1
fi

# Clearing all iptables ipv4/v6 chains
$IPT -F
$IPT -F -t nat
$IPT -F -t mangle
$IPT -X
$IPT -t nat -X
$IPT -t mangle -X

$IPT6 -F
$IPT6 -F -t nat 2>/dev/null || true
$IPT6 -F -t mangle
$IPT6 -X
$IPT6 -t nat -X 2>/dev/null || true
$IPT6 -t mangle -X

# Add chain WHITELIST
$IPT -N WHITELIST
$IPT -A WHITELIST -s 91.150.150.141/32 -m comment --comment "admin-1" -j ACCEPT
$IPT -A WHITELIST -s 86.91.111.155/32 -m comment --comment "admin-2" -j ACCEPT
$IPT -A WHITELIST -j RETURN

# Default Drop
$IPT -P INPUT DROP
$IPT -P OUTPUT DROP
$IPT -P FORWARD DROP

$IPT6 -P INPUT DROP
$IPT6 -P OUTPUT DROP
$IPT6 -P FORWARD DROP

# Loopback Accept
$IPT -A INPUT -i lo -j ACCEPT
$IPT -A OUTPUT -o lo -j ACCEPT

$IPT6 -A INPUT -i lo -j ACCEPT
$IPT6 -A OUTPUT -o lo -j ACCEPT

# Accept OUT connect
$IPT -A OUTPUT -o "$WAN" -j ACCEPT

# Accept ESTABLISHED,RELATED
$IPT -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
$IPT -A OUTPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
$IPT -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# MTU no-fragmentation
$IPT -I FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu

# Drop Invalid
$IPT -A INPUT -m conntrack --ctstate INVALID -j DROP
$IPT -A FORWARD -m conntrack --ctstate INVALID -j DROP

# Drop NEW packets without SYN
$IPT -A INPUT -p tcp ! --syn -m conntrack --ctstate NEW -j DROP
$IPT -A OUTPUT -p tcp ! --syn -m conntrack --ctstate NEW -j DROP

# All ICMP
# $IPT -A INPUT -p icmp -j ACCEPT

$IPT -A INPUT -p icmp --icmp-type echo-request -j ACCEPT
$IPT -A INPUT -p icmp --icmp-type echo-reply -j ACCEPT
$IPT -A INPUT -p icmp --icmp-type destination-unreachable -j ACCEPT
$IPT -A INPUT -p icmp --icmp-type time-exceeded -j ACCEPT
$IPT -A INPUT -p icmp --icmp-type fragmentation-needed -j ACCEPT

# WHITELIST list
$IPT -A INPUT -i "$WAN" -p tcp --dport 22 -m comment --comment "ssh" -j WHITELIST

# HTTP/HTTPS
$IPT -A INPUT -i "$WAN" -p tcp --dport 80 -m comment --comment "http" -j ACCEPT
$IPT -A INPUT -i "$WAN" -p tcp --dport 443 -m comment --comment "https" -j ACCEPT
$IPT -A INPUT -i "$WAN" -p udp --dport 443 -m comment --comment "https-udp" -j ACCEPT

# Logging Drop (with a limit)
# $IPT -A INPUT -m limit --limit 5/min --limit-burst 10 \
#  -j LOG --log-prefix "IPTABLES-DROP: " --log-level 4

# Save rules
mkdir -p /etc/iptables
iptables-save > /etc/iptables/rules.v4
ip6tables-save > /etc/iptables/rules.v6

echo "[OK] iptables rules applied and saved"
