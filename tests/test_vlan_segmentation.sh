#!/usr/bin/env bash
# test_vlan_segmentation.sh – TC29: phân đoạn mạng trụ sở bằng VLAN 802.1Q.
#   switch_tru_so: cổng eth1 là trunk (VLAN 10, 11, 12, 20) nối router_tru_so; eth2/eth3/eth4 là cổng access
#   VLAN 10 Kế toán (may_ke_toan), VLAN 11 Kinh doanh (may_kinh_doanh), VLAN 12 Kỹ thuật (may_ky_thuat).
#   eth5 là trunk VLAN 20 xuống switch_may_chu; ở đó eth2 (may_chu_web), eth3 (may_chu_dns) là cổng access VLAN 20.
#   Kiểm tra: (1) bảng VLAN của switch đúng thiết kế, (2) mỗi máy ping được gateway của VLAN mình,
#   (3) khác VLAN thì KHÔNG thấy nhau ở lớp 2 (ARP không trả lời), (4) nhưng đi được qua router (định tuyến liên VLAN).
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./tests/test_vlan_segmentation.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"

bat_dau_tc TC29 "VLAN 802.1Q o tru so: trunk, access, cach ly lop 2, dinh tuyen lien VLAN" vlan_tru_so
ok=0
chay docker exec switch_tru_so bridge vlan show
chay docker exec switch_may_chu bridge vlan show
vlan_cong() { docker exec "$1" bridge -j vlan show dev "$2" \
  | jq -r --arg d "$2" '.[] | select(.ifname==$d) | .vlans[] | "\(.vlan)\(if (.flags // []) | index("PVID") then "P" else "" end)"' | sort | tr '\n' ' '; }
for p in "switch_tru_so:eth1:10 11 12 20 " "switch_tru_so:eth2:10P " "switch_tru_so:eth3:11P " "switch_tru_so:eth4:12P " "switch_tru_so:eth5:20 " \
         "switch_may_chu:eth1:20 " "switch_may_chu:eth2:20P " "switch_may_chu:eth3:20P "; do
  IFS=: read -r sw cong kv <<<"$p"; thuc=$(vlan_cong "$sw" "$cong")
  ghi "$sw $cong: VLAN [$thuc] (ky vong [$kv])"; [ "$thuc" = "$kv" ] || ok=1
done

declare -A IP=([may_ke_toan]=192.168.10.100 [may_kinh_doanh]=192.168.11.100 [may_ky_thuat]=192.168.12.100 [may_chu_web]=192.168.20.10)
declare -A GW=([may_ke_toan]=192.168.10.1 [may_kinh_doanh]=192.168.11.1 [may_ky_thuat]=192.168.12.1 [may_chu_web]=192.168.20.1)
for m in may_ke_toan may_kinh_doanh may_ky_thuat may_chu_web; do
  if docker exec "$m" ping -c 2 -W 1 "${GW[$m]}" >/dev/null 2>&1; then ghi "OK    $m -> gateway ${GW[$m]}"
  else ghi "LOI   $m -> gateway ${GW[$m]}"; ok=1; fi
done

# Cách ly lớp 2: gửi ARP thẳng tới IP máy VLAN khác. Cùng miền quảng bá thì máy kia sẽ trả lời.
for cap in "may_ke_toan may_kinh_doanh" "may_ke_toan may_ky_thuat" "may_kinh_doanh may_ky_thuat" "may_ke_toan may_chu_web"; do
  set -- $cap
  tl=$(docker exec "$1" arping -c 2 -w 3 -I eth1 "${IP[$2]}" 2>/dev/null | grep -c "reply from")
  ghi "arping $1 -> $2 (${IP[$2]}): $tl tra loi (ky vong 0)"; [ "$tl" = 0 ] || ok=1
done

# Định tuyến liên VLAN: ping được và chặng đầu tiên là gateway VLAN nguồn (router_tru_so)
for cap in "may_ke_toan may_kinh_doanh" "may_kinh_doanh may_ky_thuat" "may_ky_thuat may_ke_toan" "may_ke_toan may_chu_web"; do
  set -- $cap
  docker exec "$1" ping -c 3 -W 1 "${IP[$2]}" >/dev/null 2>&1 && ghi "OK    ping $1 -> $2" || { ghi "LOI   ping $1 -> $2"; ok=1; }
  duong=$(docker exec "$1" traceroute -n -w 1 -q 1 "${IP[$2]}" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' ')
  ghi "traceroute $1 -> $2: $duong"; [ "$duong" = "${GW[$1]} ${IP[$2]} " ] || ok=1
done
ket_qua TC29 $ok "trunk 10/11/12/20, may chu VLAN 20, access dung VLAN; khac VLAN khong ARP duoc nhau; lien VLAN qua router_tru_so"
exit "$so_fail"
