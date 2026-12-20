#!/usr/bin/env bash
# test_isp_redundancy.sh – TC31, TC32: công ty dùng 2 nhà mạng (BGP multihoming).
#   router_bien (AS65001) nối router_nha_mang (AS65000, đường CHÍNH) và router_nha_mang_2 (AS65002, DỰ PHÒNG).
#   Chiều đi: tuyến từ nhà mạng 1 được gán local-preference 200 nên luôn được chọn.
#   Chiều về: quảng bá sang nhà mạng 2 kèm AS-path prepend 3 lần để Internet cũng ưu tiên nhà mạng 1.
#   TC31 kiểm tra chính sách khi cả hai đường đều tốt.
#   TC32 "rút dây" nhà mạng 1 (ip link set eth3 down trên router_bien): lưu lượng phải tự chuyển sang
#        nhà mạng 2, đo thời gian gián đoạn; cắm lại thì quay về nhà mạng 1.
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./tests/test_isp_redundancy.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
ISP1=203.0.113.1; ISP2=203.0.113.5; INET=198.51.100.10
nexthop() { docker exec router_bien vtysh -c "show ip route $1 json" | jq -r '.[][0].nexthops[0].ip // empty'; }
duong_ra() { docker exec may_tinh_chi_nhanh traceroute -n -w 1 -q 1 "$INET" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' '; }

# ---------- TC31: chính sách hai nhà mạng ----------
bat_dau_tc TC31 "Hai nha mang: 2 phien eBGP Established, nha mang 1 la duong chinh (local-pref 200, prepend sang nha mang 2)" hai_nha_mang
ok=0
chay docker exec router_bien vtysh -c "show bgp summary"
so=$(docker exec router_bien vtysh -c 'show bgp summary json' | jq '[.ipv4Unicast.peers[] | select(.state=="Established")] | length')
ghi "router_bien: $so phien Established (ky vong 2)"; [ "$so" = 2 ] || ok=1
chay docker exec router_bien vtysh -c "show bgp ipv4 unicast 198.51.100.0/24"
lp=$(docker exec router_bien vtysh -c 'show bgp ipv4 unicast 198.51.100.0/24 json' | jq -r '.paths[] | select(.bestpath.overall==true) | "\(.nexthops[0].ip) \(.locPrf)"')
ghi "duong tot nhat toi 198.51.100.0/24: $lp (ky vong $ISP1 200)"; [ "$lp" = "$ISP1 200" ] || ok=1
chay docker exec router_nha_mang_2 vtysh -c "show bgp ipv4 unicast 192.168.20.0/24"
aspath=$(docker exec router_nha_mang_2 vtysh -c 'show bgp ipv4 unicast 192.168.20.0/24 json' | jq -r '.paths[] | select(.bestpath.overall==true) | .aspath.string')
ghi "nha mang 2 chon duong ve cong ty qua AS-path: $aspath (ky vong 65000 65001 – vong qua nha mang 1)"; [ "$aspath" = "65000 65001" ] || ok=1
d=$(duong_ra); ghi "traceroute chi nhanh -> Internet: $d"; grep -qw "$ISP1" <<<"$d" || ok=1
ket_qua TC31 $ok "2 phien Established; ra Internet qua nha mang 1 (local-pref 200); chieu ve uu tien nha mang 1 (prepend)"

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
sleep 3
d=$(duong_ra); ghi "traceroute khi su co: $d"; grep -qw "$ISP2" <<<"$d" || ok=1
docker exec may_tinh_chi_nhanh_2 ping -c 3 -W 1 "$INET" >/dev/null 2>&1 && ghi "OK    chi nhanh 2 van ra Internet" || { ghi "LOI   chi nhanh 2 mat Internet"; ok=1; }
sleep 10
ghi "$(date +%T) cam lai day nha mang 1"
docker exec router_bien ip link set eth3 up
cho_den 90 sh -c "[ \"\$(docker exec router_bien vtysh -c 'show ip route $INET json' | jq -r '.[][0].nexthops[0].ip // empty')\" = $ISP1 ]" \
  && ghi "$(date +%T) da quay ve nha mang 1" || { ghi "khong quay ve nha mang 1"; ok=1; }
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
