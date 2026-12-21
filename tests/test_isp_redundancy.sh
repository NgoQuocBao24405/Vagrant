#!/usr/bin/env bash
# test_isp_redundancy.sh – TC31, TC32: công ty dùng 2 nhà mạng (BGP multihoming).
#   router_bien (AS65001) nối router_nha_mang (AS65000, đường CHÍNH) và router_nha_mang_2 (AS65002, DỰ PHÒNG).
#   Tuyến mặc định chính: tĩnh qua nhà mạng 1 (AD 1). Dự phòng: floating static qua nhà mạng 2 (AD 250).
#   Mạng 198.51.100.0/24 học qua BGP từ cả hai; đường qua nhà mạng 1 có AS-path ngắn hơn nên được chọn.
#   Thiết kế này dùng chung với mô hình Packet Tracer (packet_tracer/viqora.pkt).
#   TC31 kiểm tra chính sách khi cả hai đường đều tốt.
#   TC32 "rút dây" nhà mạng 1 (ip link set eth3 down trên router_bien): lưu lượng phải tự chuyển sang
#        nhà mạng 2, đo thời gian gián đoạn; cắm lại thì quay về nhà mạng 1.
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./tests/test_isp_redundancy.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
ISP1=203.0.113.1; ISP2=203.0.113.5; INET=198.51.100.10
nexthop() { docker exec router_bien vtysh -c "show ip route $1 json" | jq -r '.[][0].nexthops[0].ip // empty'; }
# Tuyến mặc định đang dùng: "<giao thức> <AD> <next-hop>"
mac_dinh() { docker exec router_bien vtysh -c "show ip route 0.0.0.0/0 json" | jq -r "[.[][] | select(.selected==true)][0] | \"\(.protocol) \(.distance) \(.nexthops[0].ip)\""; }
mac_dinh_la() { [ "$(mac_dinh)" = "$1" ]; }
duong_ra() { docker exec may_tinh_chi_nhanh traceroute -n -w 1 -q 1 "$INET" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' '; }

# ---------- TC31: chính sách hai nhà mạng ----------
bat_dau_tc TC31 "Hai nha mang: 2 phien eBGP Established, nha mang 1 la duong chinh (static AD 1), nha mang 2 du phong (floating static AD 250)" hai_nha_mang
ok=0
chay docker exec router_bien vtysh -c "show bgp summary"
so=$(docker exec router_bien vtysh -c 'show bgp summary json' | jq '[.ipv4Unicast.peers[] | select(.state=="Established")] | length')
ghi "router_bien: $so phien Established (ky vong 2)"; [ "$so" = 2 ] || ok=1
chay docker exec router_bien vtysh -c "show bgp ipv4 unicast 198.51.100.0/24"
nh=$(nexthop $INET); ghi "198.51.100.0/24 di qua: $nh (ky vong $ISP1)"; [ "$nh" = "$ISP1" ] || ok=1
chay docker exec router_bien vtysh -c "show ip route 0.0.0.0/0"
md=$(mac_dinh); ghi "tuyen mac dinh dang dung: $md (ky vong static 1 $ISP1)"; [ "$md" = "static 1 $ISP1" ] || ok=1
chay docker exec router_bien vtysh -c "show running-config staticd"
kq=$(docker exec router_bien vtysh -c "show running-config"); grep -q "^ip route 0.0.0.0/0 $ISP2 250$" <<<"$kq" || { ghi "thieu floating static qua nha mang 2"; ok=1; }
d=$(duong_ra); ghi "traceroute chi nhanh -> Internet: $d"; grep -qw "$ISP1" <<<"$d" || ok=1
ket_qua TC31 $ok "2 phien Established; ra Internet qua nha mang 1 (static AD 1); floating static AD 250 qua nha mang 2 san sang"

# ---------- TC32: sự cố nhà mạng 1, tự chuyển sang nhà mạng 2 ----------
bat_dau_tc TC32 "Su co nha mang 1: rut day router_bien eth3, luu luong tu chuyen sang nha mang 2 roi quay ve" chuyen_nha_mang
ok=0
PING=$(mktemp)
docker exec may_tinh_chi_nhanh ping -i 0.2 -W 1 -c 300 "$INET" > "$PING" 2>&1 & pid=$!
sleep 5
ghi "$(date +%T) rut day nha mang 1 (router_bien eth3 down)"
docker exec router_bien ip link set eth3 down
cho_den 60 sh -c "[ \"\$(docker exec router_bien vtysh -c 'show ip route $INET json' | jq -r '.[][0].nexthops[0].ip // empty')\" = $ISP2 ]" \
  && ghi "$(date +%T) router_bien da chuyen sang nha mang 2 ($ISP2)" || { ghi "khong chuyen duoc sang nha mang 2"; ok=1; }
cho_den 10 mac_dinh_la "static 250 $ISP2" || ok=1
ghi "tuyen mac dinh khi su co: $(mac_dinh) (ky vong static 250 $ISP2)"
sleep 3
d=$(duong_ra); ghi "traceroute khi su co: $d"; grep -qw "$ISP2" <<<"$d" || ok=1
docker exec may_tinh_chi_nhanh_2 ping -c 3 -W 1 "$INET" >/dev/null 2>&1 && ghi "OK    chi nhanh 2 van ra Internet" || { ghi "LOI   chi nhanh 2 mat Internet"; ok=1; }
sleep 10
ghi "$(date +%T) cam lai day nha mang 1"
docker exec router_bien ip link set eth3 up
cho_den 90 sh -c "[ \"\$(docker exec router_bien vtysh -c 'show ip route $INET json' | jq -r '.[][0].nexthops[0].ip // empty')\" = $ISP1 ]" \
  && ghi "$(date +%T) da quay ve nha mang 1" || { ghi "khong quay ve nha mang 1"; ok=1; }
cho_den 10 mac_dinh_la "static 1 $ISP1" || ok=1
ghi "tuyen mac dinh sau khi cam lai: $(mac_dinh) (ky vong static 1 $ISP1)"
wait "$pid"; cat "$PING" >> "$CUR"
mat=$(khoang_mat_dai_nhat "$PING" 0.2)
gui=$(grep -oE '[0-9]+ packets transmitted' "$PING" | cut -d' ' -f1); nhan=$(grep -oE '[0-9]+ received' "$PING" | cut -d' ' -f1)
ghi "ping may_tinh_chi_nhanh -> Internet moi 0,2 s: gui $gui, nhan $nhan, gian doan dai nhat ${mat} s"
ghi_so_lieu "TC32,1,chuyen_nha_mang,$mat,s"
[ "${nhan:-0}" -gt 0 ] || ok=1
d=$(duong_ra); ghi "traceroute sau khi cam lai: $d"; grep -qw "$ISP1" <<<"$d" || ok=1
rm -f "$PING"
ket_qua TC32 $ok "rut day nha mang 1 -> tu chuyen nha mang 2 (gian doan ${mat} s); cam lai -> quay ve nha mang 1"

in_tong_ket TC31_32_tong_ket.log "hai nha mang"
exit "$so_fail"
