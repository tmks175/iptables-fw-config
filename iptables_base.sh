#!/bin/bash
#
# Declaring variables
export IPT="iptables"

# Wan interface
export WAN=eth0
export WAN_IP=190.190.193.95

# Clearing all iptables chains
$IPT -F
$IPT -F -t nat
$IPT -F -t mangle
$IPT -X
$IPT -t nat -X
$IPT -t mangle -X

ip6tables -F
ip6tables -X

# Add chain WHITELIST
$IPT -N WHITELIST
$IPT -A WHITELIST -s 191.181.181.91/32 -m comment --comment "admin-1" -j ACCEPT
$IPT -A WHITELIST -s 192.90.192.81/32 -m comment --comment "admin-2" -j ACCEPT
# other IP addresses
$IPT -A WHITELIST -j RETURN

# Drop default ipv4
$IPT -P INPUT DROP
$IPT -P OUTPUT DROP
$IPT -P FORWARD DROP

# Drop default ipv6
ip6tables -P INPUT DROP
ip6tables -P OUTPUT DROP
ip6tables -P FORWARD DROP

# Loopback accept ipv4
$IPT -A INPUT -i lo -j ACCEPT
$IPT -A OUTPUT -o lo -j ACCEPT

# Loopback accept ipv6
ip6tables -A INPUT -i lo -j ACCEPT
ip6tables -A OUTPUT -o lo -j ACCEPT

# Accept OUT connect
$IPT -A OUTPUT -o $WAN -j ACCEPT

# Accept ESTABLISHED
$IPT -A INPUT -p all -m state --state ESTABLISHED,RELATED -j ACCEPT
$IPT -A OUTPUT -p all -m state --state ESTABLISHED,RELATED -j ACCEPT
$IPT -A FORWARD -p all -m state --state ESTABLISHED,RELATED -j ACCEPT

# MTU no-fragmentation
$IPT -I FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu

# Drop invalid
$IPT -A INPUT -m state --state INVALID -j DROP
$IPT -A FORWARD -m state --state INVALID -j DROP

# Drop NEW packets without SYN
$IPT -A INPUT -p tcp ! --syn -m state --state NEW -j DROP
$IPT -A OUTPUT -p tcp ! --syn -m state --state NEW -j DROP

# All ICMP
$IPT -A INPUT -p icmp -j ACCEPT

# Rules WHITELIST
$IPT -A INPUT -i $WAN -p tcp --dport 22 -m comment --comment "ssh" -j WHITELIST

# $IPT -A INPUT -i $WAN -s 190.190.191.14 -p tcp --dport 22 -j ACCEPT

$IPT -A INPUT -i $WAN -p tcp --dport 80 -m comment --comment "http" -j ACCEPT
$IPT -A INPUT -i $WAN -p tcp --dport 443 -m comment --comment "https" -j ACCEPT
$IPT -A INPUT -i $WAN -p udp --dport 443 -m comment --comment "https-udp" -j ACCEPT

# Writing rules
iptables-save > /etc/iptables/rules.v4
ip6tables-save > /etc/iptables/rules.v6
