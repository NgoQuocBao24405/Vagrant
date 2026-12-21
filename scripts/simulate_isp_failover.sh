#!/usr/bin/env bash
# simulate_isp_failover.sh – trình diễn sự cố nhà mạng: "rút dây" nhà mạng 1 (router_bien eth3),
# công ty tự chuyển sang nhà mạng 2 nhờ tuyến tĩnh dự phòng (floating static) và BGP, rồi "cắm lại" thì tự quay về nhà mạng 1.
# Dùng khi demo trước hội đồng; số đo chính thức nằm ở tests/test_isp_redundancy.sh (TC31, TC32).
# Chạy trong máy ảo khi lab đang chạy:  cd /vagrant && ./scripts/simulate_isp_failover.sh   (-b: nhấn Enter từng bước)
set -euo pipefail
cd "$(dirname "$0")/.."
INET=198.51.100.10; PC=may_tinh_chi_nhanh
B=$'\e[1m'; X=$'\e[32m'; D=$'\e[31m'; C=$'\e[36m'; R=$'\e[0m'
TUNG_BUOC=0; [ "${1:-}" = "-b" ] && TUNG_BUOC=1
cho() { [ "$TUNG_BUOC" = 1 ] && read -r -p "  (Enter để tiếp tục) " _ || sleep 1; }
ten_nm() { case "$1" in 203.0.113.1) echo "nhà mạng 1 (AS65000)";; 203.0.113.5) echo "nhà mạng 2 (AS65002)";; *) echo "$1";; esac; }
nexthop() { docker exec router_bien vtysh -c "show ip route $INET json" | jq -r '.[][0].nexthops[0].ip // "không có"'; }
duong()   { docker exec "$PC" traceroute -n -w 1 -q 1 "$INET" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' '; }
trang_thai() {
  local nh; nh=$(nexthop)
  echo "  router_bien ra Internet qua: ${B}$(ten_nm "$nh")${R}"
  echo "  Đường đi $PC → Internet:    $(duong)"
  if docker exec "$PC" ping -c 2 -W 1 "$INET" >/dev/null 2>&1; then echo "  Ping Internet:               ${X}THÔNG${R}"; else echo "  Ping Internet:               ${D}MẤT${R}"; fi
}
trap 'docker exec router_bien ip link set eth3 up >/dev/null 2>&1 || true' EXIT

echo; echo "${B}${C}1) Bình thường: hai nhà mạng đều tốt, nhà mạng 1 là đường chính (tuyến tĩnh AD 1)${R}"
docker exec router_bien vtysh -c "show bgp summary" | sed -n '/Neighbor/,/^$/p' | sed 's/^/  /'
trang_thai; cho

echo; echo "${B}${C}2) Sự cố: rút dây nhà mạng 1 (router_bien eth3 down)${R}"
docker exec router_bien ip link set eth3 down
t0=$(date +%s.%N)
until [ "$(nexthop)" = 203.0.113.5 ]; do sleep 0.2; done
echo "  Đã chuyển sang nhà mạng 2 sau ${B}$(printf '%.1f' "$(echo "$(date +%s.%N) - $t0" | bc)") giây${R}"
trang_thai; cho

echo; echo "${B}${C}3) Khắc phục: cắm lại dây nhà mạng 1${R}"
docker exec router_bien ip link set eth3 up
until [ "$(nexthop)" = 203.0.113.1 ]; do sleep 1; done
trang_thai
echo; echo "${X}Kết luận: mất một nhà mạng, công ty vẫn ra Internet; nhà mạng 1 trở lại thì tự quay về đường chính.${R}"
