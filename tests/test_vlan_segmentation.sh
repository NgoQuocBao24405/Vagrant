#!/usr/bin/env bash
# test_vlan_segmentation.sh – TC29: phân đoạn mạng trụ sở bằng VLAN 802.1Q.
#   switch_tru_so: cổng eth1 là trunk (VLAN 10, 11, 12) nối router_tru_so; eth2/eth3/eth4 là cổng access
#   VLAN 10 Kế toán (may_ke_toan), VLAN 11 Kinh doanh (may_kinh_doanh), VLAN 12 Kỹ thuật (may_ky_thuat).
#   Kiểm tra: (1) bảng VLAN của switch đúng thiết kế, (2) mỗi máy ping được gateway của VLAN mình,
#   (3) khác VLAN thì KHÔNG thấy nhau ở lớp 2 (ARP không trả lời), (4) nhưng đi được qua router (định tuyến liên VLAN).
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./tests/test_vlan_segmentation.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"

bat_dau_tc TC29 "VLAN 802.1Q o tru so: trunk, access, cach ly lop 2, dinh tuyen lien VLAN" vlan_tru_so
ok=0
chay docker exec switch_tru_so bridge vlan show
vlan_cong() { docker exec switch_tru_so bridge -j vlan show dev "$1" \
  | jq -r --arg d "$1" '.[] | select(.ifname==$d) | .vlans[] | "\(.vlan)\(if (.flags // []) | index("PVID") then "P" else "" end)"' | sort | tr '\n' ' '; }
for p in "eth1:10 11 12 " "eth2:10P " "eth3:11P " "eth4:12P "; do
  cong=${p%%:*}; kv=${p#*:}; thuc=$(vlan_cong "$cong")
  ghi "switch_tru_so $cong: VLAN [$thuc] (ky vong [$kv])"; [ "$thuc" = "$kv" ] || ok=1
done

declare -A IP=([may_ke_toan]=192.168.10.100 [may_kinh_doanh]=192.168.11.100 [may_ky_thuat]=192.168.12.100)
declare -A GW=([may_ke_toan]=192.168.10.1 [may_kinh_doanh]=192.168.11.1 [may_ky_thuat]=192.168.12.1)
for m in may_ke_toan may_kinh_doanh may_ky_thuat; do
  if docker exec "$m" ping -c 2 -W 1 "${GW[$m]}" >/dev/null 2>&1; then ghi "OK    $m -> gateway ${GW[$m]}"
  else ghi "LOI   $m -> gateway ${GW[$m]}"; ok=1; fi
done

# Cách ly lớp 2: gửi ARP thẳng tới IP máy VLAN khác. Cùng miền quảng bá thì máy kia sẽ trả lời.
for cap in "may_ke_toan may_kinh_doanh" "may_ke_toan may_ky_thuat" "may_kinh_doanh may_ky_thuat"; do
  set -- $cap
  tl=$(docker exec "$1" arping -c 2 -w 3 -I eth1 "${IP[$2]}" 2>/dev/null | grep -c "reply from")
  ghi "arping $1 -> $2 (${IP[$2]}): $tl tra loi (ky vong 0)"; [ "$tl" = 0 ] || ok=1
done

# Định tuyến liên VLAN: ping được và chặng đầu tiên là gateway VLAN nguồn (router_tru_so)
for cap in "may_ke_toan may_kinh_doanh" "may_kinh_doanh may_ky_thuat" "may_ky_thuat may_ke_toan"; do
  set -- $cap
  docker exec "$1" ping -c 3 -W 1 "${IP[$2]}" >/dev/null 2>&1 && ghi "OK    ping $1 -> $2" || { ghi "LOI   ping $1 -> $2"; ok=1; }
  duong=$(docker exec "$1" traceroute -n -w 1 -q 1 "${IP[$2]}" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' ')
  ghi "traceroute $1 -> $2: $duong"; [ "$duong" = "${GW[$1]} ${IP[$2]} " ] || ok=1
done
ket_qua TC29 $ok "trunk 10/11/12, access dung VLAN; khac VLAN khong ARP duoc nhau; lien VLAN qua router_tru_so"
exit "$so_fail"
