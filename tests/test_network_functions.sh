#!/usr/bin/env bash
# test_network_functions.sh – bộ kiểm thử chức năng của lab "viqora" (TC13–TC17).
# Đây là script "chạy tất cả": mỗi kiểm tra in PASS/FAIL, exit code = số kiểm tra FAIL.
# Cùng một script được dùng khi chạy tay trong VM, trong chu kỳ tái lập (TC25) và trong CI (TC24).
#   cd /vagrant && ./tests/test_network_functions.sh
#   BO_QUA_TC15=1 ./tests/test_network_functions.sh   bỏ thí nghiệm "BGP không chính sách" (nhanh hơn)
# Bằng chứng: docs/evidence/TC13_..log … TC17_..log và TC13_17_tong_ket.log
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"

# Chờ lab hội tụ (OSPF Full, BGP Established, có tuyến) tối đa 120 s trước khi kiểm tra
t0=$SECONDS
if cho_den 120 lab_hoi_tu; then echo "Lab hoi tu sau $((SECONDS-t0)) s"; else echo "CANH BAO: lab chua hoi tu sau 120 s" >&2; fi

# ---------- TC13: OSPF hai vùng ----------
bat_dau_tc TC13 "OSPF nhieu vung: router noi bo du lang gieng Full, router_chi_nhanh co tuyen IA va E2" ospf_hai_vung
ok=0
for rn in router_tru_so:3 router_chi_nhanh:2 router_bien:2 router_chi_nhanh_2:1; do
  r=${rn%:*}; n=${rn#*:}
  chay docker exec "$r" vtysh -c "show ip ospf neighbor"
  ospf_full "$r" "$n" || { ghi "$r: thieu lang gieng Full (can $n)"; ok=1; }
done
chay docker exec router_chi_nhanh vtysh -c "show ip route ospf"
docker exec router_chi_nhanh vtysh -c "show ip ospf route" | grep -E '192\.168\.(10|20)\.0/24' | grep -c IA | grep -qx 2 || ok=1
docker exec router_chi_nhanh vtysh -c "show ip ospf route" | grep -E '0\.0\.0\.0/0' | grep -q E2 || ok=1
ket_qua TC13 $ok "router_tru_so 3, router_chi_nhanh 2, router_bien 2, router_chi_nhanh_2 1 lang gieng Full; router_chi_nhanh co N IA 192.168.10/20.0 va N E2 0.0.0.0/0"

# ---------- TC14: eBGP có chính sách ----------
bat_dau_tc TC14 "eBGP router_bien voi 2 nha mang (AS65000, AS65002): phien Established, trao doi dung tien to theo route-map" ebgp
ok=0
chay docker exec router_bien vtysh -c "show bgp summary"
chay docker exec router_bien vtysh -c "show bgp ipv4 unicast"
chay docker exec router_nha_mang vtysh -c "show bgp ipv4 unicast"
bgp_up router_bien || ok=1
bgp_up router_nha_mang || ok=1
bgp_up router_nha_mang_2 || ok=1
nhan_bien=$(docker exec router_bien vtysh -c "show bgp ipv4 unicast json" | jq -r '.routes | keys[]' | sort | tr '\n' ' ')
nhan_isp=$(docker exec router_nha_mang vtysh -c "show bgp ipv4 unicast json" | jq -r '.routes | keys[]' | grep '^192\.168\.' | sort | tr '\n' ' ')
ghi "router_bien co cac tien to: $nhan_bien"
ghi "router_nha_mang nhan tu viqora: $nhan_isp"
for p in 0.0.0.0/0 198.51.100.0/24; do echo "$nhan_bien" | grep -qw "$p" || ok=1; done
[ "$nhan_isp" = "192.168.10.0/24 192.168.11.0/24 192.168.12.0/24 192.168.20.0/24 192.168.30.0/24 192.168.40.0/24 " ] || ok=1
ket_qua TC14 $ok "Established; router_bien nhan 0.0.0.0/0 + 198.51.100.0/24; router_nha_mang nhan dung 6 mang noi bo"

# ---------- TC15: eBGP không có chính sách (RFC 8212) ----------
if [ "${BO_QUA_TC15:-0}" != 1 ]; then
  bat_dau_tc TC15 "Go route-map tren router_nha_mang: FRR khong nhan, khong gui tuyen eBGP (Policy)" bgp_khong_chinh_sach
  ok=0
  chay docker exec router_nha_mang vtysh -c "conf t" -c "router bgp 65000" -c "address-family ipv4 unicast" \
    -c "no neighbor 203.0.113.2 route-map RM_KHACH_VIQORA_IN in" -c "no neighbor 203.0.113.2 route-map RM_KHACH_VIQORA_OUT out" -c "end" \
    -c "clear bgp 203.0.113.2"
  cho_den 60 bgp_up router_nha_mang; sleep 5
  chay docker exec router_nha_mang vtysh -c "show bgp summary"
  docker exec router_nha_mang vtysh -c "show bgp summary" | grep -q '(Policy)' || ok=1
  # router_bien van co duong qua nha mang 2, nen chi kiem tra: KHONG con duong nao hoc tu nha mang 1 (203.0.113.1)
  tu_nm1=$(docker exec router_bien vtysh -c "show bgp ipv4 unicast 198.51.100.0/24 json" | jq '[.paths[]? | select(.peer.peerId=="203.0.113.1")] | length')
  ghi "router_bien: so duong toi 198.51.100.0/24 hoc tu nha mang 1 = $tu_nm1 (ky vong 0)"
  [ "$tu_nm1" = 0 ] || ok=1
  # Khôi phục chính sách (không lưu cấu hình: configs/ vẫn là nguồn sự thật)
  chay docker exec router_nha_mang vtysh -c "conf t" -c "router bgp 65000" -c "address-family ipv4 unicast" \
    -c "neighbor 203.0.113.2 route-map RM_KHACH_VIQORA_IN in" -c "neighbor 203.0.113.2 route-map RM_KHACH_VIQORA_OUT out" -c "end" \
    -c "clear bgp 203.0.113.2"
  tu_nm1_lai() { [ "$(docker exec router_bien vtysh -c 'show bgp ipv4 unicast 198.51.100.0/24 json' | jq '[.paths[]? | select(.peer.peerId=="203.0.113.1")] | length')" -ge 1 ]; }
  cho_den 90 tu_nm1_lai && cho_den 60 co_tuyen router_chi_nhanh 0.0.0.0/0 || ok=1
  chay docker exec router_nha_mang vtysh -c "show bgp summary"
  ket_qua TC15 $ok "khong route-map -> (Policy), khong trao doi tuyen; khoi phuc route-map -> trao doi lai binh thuong"
fi

# ---------- TC16: ma trận ping 5 máy và traceroute ----------
bat_dau_tc TC16 "Ma tran ping giua 8 may (28 cap, 2 chieu) va traceroute theo duong thiet ke" ma_tran_ping
ok=0
declare -A IP=([may_ke_toan]=192.168.10.100 [may_kinh_doanh]=192.168.11.100 [may_ky_thuat]=192.168.12.100 \
               [may_tinh_chi_nhanh]=192.168.30.100 [may_tinh_chi_nhanh_2]=192.168.40.100 [may_chu_web]=192.168.20.10 \
               [may_chu_dns]=192.168.20.53 [may_ngoai_internet]=198.51.100.10)
MAY=(may_ke_toan may_kinh_doanh may_ky_thuat may_tinh_chi_nhanh may_tinh_chi_nhanh_2 may_chu_web may_chu_dns may_ngoai_internet)
dat=0; tong=0
for a in "${MAY[@]}"; do for b in "${MAY[@]}"; do [ "$a" = "$b" ] && continue
  tong=$((tong+1))
  if docker exec "$a" ping -c 3 -W 1 "${IP[$b]}" >/dev/null 2>&1; then dat=$((dat+1)); ghi "OK    $a -> $b (${IP[$b]})"
  else ok=1; ghi "LOI   $a -> $b (${IP[$b]})"; fi
done; done
ghi "Ma tran ping: $dat/$tong chieu dat"
tr_dung() { local duong; duong=$(docker exec may_tinh_chi_nhanh traceroute -n -w 1 -q 1 "$1" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' ')
  ghi "traceroute $1: $duong (ky vong: $2)"; [ "$duong" = "$2 " ]; }
tr_dung 192.168.20.10 "192.168.30.1 10.0.0.5 192.168.20.10" || ok=1
tr_dung 198.51.100.10 "192.168.30.1 10.0.0.10 203.0.113.1 198.51.100.10" || ok=1
ket_qua TC16 $ok "ping $dat/$tong chieu; traceroute chi nhanh -> web qua router_tru_so, -> Internet qua router_bien"

# ---------- TC17: DNS và Web ----------
bat_dau_tc TC17 "DNS va HTTP: phan giai web.viqora.lab, tai trang, ten khong ton tai tra NXDOMAIN" dns_web
ok=0
chay docker exec may_tinh_chi_nhanh dig @192.168.20.53 web.viqora.lab +short
chay docker exec may_tinh_chi_nhanh dig @192.168.20.53 www.viqora.lab +short
[ "$(docker exec may_tinh_chi_nhanh dig @192.168.20.53 web.viqora.lab +short)" = 192.168.20.10 ] || ok=1
docker exec may_tinh_chi_nhanh dig @192.168.20.53 khongco.viqora.lab | tee -a "$CUR" | grep -q NXDOMAIN || ok=1
ma=$(docker exec may_tinh_chi_nhanh curl -s -o /dev/null -w '%{http_code}' --max-time 5 http://web.viqora.lab)
ghi "curl http://web.viqora.lab tu may_tinh_chi_nhanh -> HTTP $ma"
[ "$ma" = 200 ] || ok=1
ket_qua TC17 $ok "web.viqora.lab = 192.168.20.10; HTTP $ma; ten la -> NXDOMAIN"

in_tong_ket TC13_17_tong_ket.log "kiem thu chuc nang"
exit "$so_fail"
