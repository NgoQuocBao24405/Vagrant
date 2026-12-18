#!/usr/bin/env bash
# kiem-thu-chuc-nang.sh – bộ kiểm thử chức năng của lab "congty" (TC13–TC17).
# Đây là script "chạy tất cả": mỗi kiểm tra in PASS/FAIL, exit code = số kiểm tra FAIL.
# Cùng một script được dùng khi chạy tay trong VM, trong chu kỳ tái lập (TC25) và trong CI (TC24).
#   cd /vagrant && ./tests/kiem-thu-chuc-nang.sh
#   BO_QUA_TC15=1 ./tests/kiem-thu-chuc-nang.sh   bỏ thí nghiệm "BGP không chính sách" (nhanh hơn)
# Bằng chứng: docs/evidence/TC13_..log … TC17_..log và TC13-17_tong-ket.log
set -uo pipefail
source "$(dirname "$0")/thu-vien-kiem-thu.sh"

# Chờ lab hội tụ (OSPF Full, BGP Established, có tuyến) tối đa 120 s trước khi kiểm tra
t0=$SECONDS
if cho_den 120 lab_hoi_tu; then echo "Lab hoi tu sau $((SECONDS-t0)) s"; else echo "CANH BAO: lab chua hoi tu sau 120 s" >&2; fi

# ---------- TC13: OSPF hai vùng ----------
bat_dau_tc TC13 "OSPF hai vung: moi router noi bo co 2 lang gieng Full, router-chi-nhanh co tuyen IA va E2" ospf-hai-vung
ok=0
for r in router-tru-so router-chi-nhanh router-bien; do
  chay docker exec "$r" vtysh -c "show ip ospf neighbor"
  ospf_full "$r" 2 || { ghi "$r: thieu lang gieng Full"; ok=1; }
done
chay docker exec router-chi-nhanh vtysh -c "show ip route ospf"
docker exec router-chi-nhanh vtysh -c "show ip ospf route" | grep -E '192\.168\.(10|20)\.0/24' | grep -c IA | grep -qx 2 || ok=1
docker exec router-chi-nhanh vtysh -c "show ip ospf route" | grep -E '0\.0\.0\.0/0' | grep -q E2 || ok=1
ket_qua TC13 $ok "3 router x 2 lang gieng Full; router-chi-nhanh co N IA 192.168.10/20.0 va N E2 0.0.0.0/0"

# ---------- TC14: eBGP có chính sách ----------
bat_dau_tc TC14 "eBGP AS65001 <-> AS65000: phien Established, trao doi dung tien to theo route-map" ebgp
ok=0
chay docker exec router-bien vtysh -c "show bgp summary"
chay docker exec router-bien vtysh -c "show bgp ipv4 unicast"
chay docker exec router-nha-mang vtysh -c "show bgp ipv4 unicast"
bgp_up router-bien || ok=1
bgp_up router-nha-mang || ok=1
nhan_bien=$(docker exec router-bien vtysh -c "show bgp ipv4 unicast json" | jq -r '.routes | keys[]' | sort | tr '\n' ' ')
nhan_isp=$(docker exec router-nha-mang vtysh -c "show bgp ipv4 unicast json" | jq -r '.routes | keys[]' | grep '^192\.168\.' | sort | tr '\n' ' ')
ghi "router-bien co cac tien to: $nhan_bien"
ghi "router-nha-mang nhan tu congty: $nhan_isp"
for p in 0.0.0.0/0 198.51.100.0/24; do echo "$nhan_bien" | grep -qw "$p" || ok=1; done
[ "$nhan_isp" = "192.168.10.0/24 192.168.20.0/24 192.168.30.0/24 " ] || ok=1
ket_qua TC14 $ok "Established; router-bien nhan 0.0.0.0/0 + 198.51.100.0/24; router-nha-mang nhan dung 3 LAN"

# ---------- TC15: eBGP không có chính sách (RFC 8212) ----------
if [ "${BO_QUA_TC15:-0}" != 1 ]; then
  bat_dau_tc TC15 "Go route-map tren router-nha-mang: FRR khong nhan, khong gui tuyen eBGP (Policy)" bgp-khong-chinh-sach
  ok=0
  chay docker exec router-nha-mang vtysh -c "conf t" -c "router bgp 65000" -c "address-family ipv4 unicast" \
    -c "no neighbor 203.0.113.2 route-map RM-CUST-IN in" -c "no neighbor 203.0.113.2 route-map RM-CUST-OUT out" -c "end" \
    -c "clear bgp 203.0.113.2"
  cho_den 60 bgp_up router-nha-mang; sleep 5
  chay docker exec router-nha-mang vtysh -c "show bgp summary"
  docker exec router-nha-mang vtysh -c "show bgp summary" | grep -q '(Policy)' || ok=1
  co_tuyen router-bien 198.51.100.0/24 && { ghi "router-bien VAN con tuyen tu nha mang (sai ky vong)"; ok=1; }
  # Khôi phục chính sách (không lưu cấu hình: configs/ vẫn là nguồn sự thật)
  chay docker exec router-nha-mang vtysh -c "conf t" -c "router bgp 65000" -c "address-family ipv4 unicast" \
    -c "neighbor 203.0.113.2 route-map RM-CUST-IN in" -c "neighbor 203.0.113.2 route-map RM-CUST-OUT out" -c "end" \
    -c "clear bgp 203.0.113.2"
  cho_den 90 co_tuyen router-bien 198.51.100.0/24 && cho_den 60 co_tuyen router-chi-nhanh 0.0.0.0/0 || ok=1
  chay docker exec router-nha-mang vtysh -c "show bgp summary"
  ket_qua TC15 $ok "khong route-map -> (Policy), khong trao doi tuyen; khoi phuc route-map -> trao doi lai binh thuong"
fi

# ---------- TC16: ma trận ping 5 máy và traceroute ----------
bat_dau_tc TC16 "Ma tran ping giua 5 may (10 cap, 2 chieu) va traceroute theo duong thiet ke" ma-tran-ping
ok=0
declare -A IP=([may-tinh-tru-so]=192.168.10.100 [may-tinh-chi-nhanh]=192.168.30.100 [may-chu-web]=192.168.20.10 \
               [may-chu-dns]=192.168.20.53 [may-ngoai-internet]=198.51.100.10)
MAY=(may-tinh-tru-so may-tinh-chi-nhanh may-chu-web may-chu-dns may-ngoai-internet)
dat=0; tong=0
for a in "${MAY[@]}"; do for b in "${MAY[@]}"; do [ "$a" = "$b" ] && continue
  tong=$((tong+1))
  if docker exec "$a" ping -c 3 -W 1 "${IP[$b]}" >/dev/null 2>&1; then dat=$((dat+1)); ghi "OK    $a -> $b (${IP[$b]})"
  else ok=1; ghi "LOI   $a -> $b (${IP[$b]})"; fi
done; done
ghi "Ma tran ping: $dat/$tong chieu dat"
tr_dung() { local duong; duong=$(docker exec may-tinh-chi-nhanh traceroute -n -w 1 -q 1 "$1" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' ')
  ghi "traceroute $1: $duong (ky vong: $2)"; [ "$duong" = "$2 " ]; }
tr_dung 192.168.20.10 "192.168.30.1 10.0.0.5 192.168.20.10" || ok=1
tr_dung 198.51.100.10 "192.168.30.1 10.0.0.10 203.0.113.1 198.51.100.10" || ok=1
ket_qua TC16 $ok "ping $dat/$tong chieu; traceroute chi nhanh -> web qua router-tru-so, -> Internet qua router-bien"

# ---------- TC17: DNS và Web ----------
bat_dau_tc TC17 "DNS va HTTP: phan giai web.congty.lab, tai trang, ten khong ton tai tra NXDOMAIN" dns-web
ok=0
chay docker exec may-tinh-chi-nhanh dig @192.168.20.53 web.congty.lab +short
chay docker exec may-tinh-chi-nhanh dig @192.168.20.53 www.congty.lab +short
[ "$(docker exec may-tinh-chi-nhanh dig @192.168.20.53 web.congty.lab +short)" = 192.168.20.10 ] || ok=1
docker exec may-tinh-chi-nhanh dig @192.168.20.53 khongco.congty.lab | tee -a "$CUR" | grep -q NXDOMAIN || ok=1
ma=$(docker exec may-tinh-chi-nhanh curl -s -o /dev/null -w '%{http_code}' --max-time 5 http://web.congty.lab)
ghi "curl http://web.congty.lab tu may-tinh-chi-nhanh -> HTTP $ma"
[ "$ma" = 200 ] || ok=1
ket_qua TC17 $ok "web.congty.lab = 192.168.20.10; HTTP $ma; ten la -> NXDOMAIN"

in_tong_ket TC13-17_tong-ket.log "kiem thu chuc nang"
exit "$so_fail"
