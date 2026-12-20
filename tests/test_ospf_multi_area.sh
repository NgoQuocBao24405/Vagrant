#!/usr/bin/env bash
# test_ospf_multi_area.sh – TC30: OSPF đa vùng với chi nhánh 2 ở vùng stub (area 2).
#   router_tru_so là ABR nối 3 vùng: area 0 (xương sống), area 1 (chi nhánh 1), area 2 (chi nhánh 2, stub).
#   Vùng stub không nhận tuyến ngoài (E2) mà chỉ nhận một tuyến mặc định do ABR sinh ra (O IA 0.0.0.0/0),
#   nhờ đó bảng định tuyến của router_chi_nhanh_2 nhỏ gọn mà vẫn ra được Internet.
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./tests/test_ospf_multi_area.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"

bat_dau_tc TC30 "OSPF da vung: router_tru_so ABR 3 vung, area 2 stub, chi nhanh 2 di duoc moi noi" ospf_da_vung
ok=0
chay docker exec router_tru_so vtysh -c "show ip ospf neighbor"
ospf_full router_tru_so 3 || { ghi "router_tru_so thieu lang gieng Full (can 3)"; ok=1; }
vung=$(docker exec router_tru_so vtysh -c "show ip ospf json" | jq -r '.areas | keys[]' | sort | tr '\n' ' ')
ghi "router_tru_so tham gia cac vung: $vung"; [ "$vung" = "0.0.0.0 0.0.0.1 0.0.0.2 " ] || ok=1
chay docker exec router_tru_so vtysh -c "show ip ospf"
kq=$(docker exec router_tru_so vtysh -c "show ip ospf"); grep -q "Area ID: 0.0.0.2 (Stub)" <<<"$kq" || { ghi "area 2 khong phai stub"; ok=1; }

chay docker exec router_chi_nhanh_2 vtysh -c "show ip ospf neighbor"
ospf_full router_chi_nhanh_2 1 || ok=1
chay docker exec router_chi_nhanh_2 vtysh -c "show ip ospf route"
kq=$(docker exec router_chi_nhanh_2 vtysh -c "show ip ospf route"); grep -qE '^N IA +0\.0\.0\.0/0' <<<"$kq" || { ghi "khong co O IA 0.0.0.0/0"; ok=1; }
e2=$(docker exec router_chi_nhanh_2 vtysh -c "show ip ospf route" | grep -c 'E2' || true)
ghi "so tuyen E2 trong vung stub: $e2 (ky vong 0)"; [ "$e2" = 0 ] || ok=1

for dich in "192.168.20.10 may_chu_web" "192.168.30.100 may_tinh_chi_nhanh" "192.168.10.100 may_ke_toan" "198.51.100.10 may_ngoai_internet"; do
  set -- $dich
  docker exec may_tinh_chi_nhanh_2 ping -c 3 -W 1 "$1" >/dev/null 2>&1 && ghi "OK    may_tinh_chi_nhanh_2 -> $2" || { ghi "LOI   may_tinh_chi_nhanh_2 -> $2"; ok=1; }
done
ten=$(docker exec may_tinh_chi_nhanh_2 dig @192.168.20.53 web.viqora.lab +short)
ghi "may_tinh_chi_nhanh_2 hoi DNS web.viqora.lab -> $ten"; [ "$ten" = 192.168.20.10 ] || ok=1
ket_qua TC30 $ok "router_tru_so ABR area 0/1/2; area 2 stub chi co O IA default, 0 tuyen E2; chi nhanh 2 toi web, LAN, Internet"
exit "$so_fail"
