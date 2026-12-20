#!/usr/bin/env bash
# test_smoke.sh – kiểm tra nhanh lab "viqora" sau khi deploy. Mỗi mục in PASS/FAIL.
# Exit code = số mục FAIL (0 = tất cả PASS).
cd "$(dirname "$0")/.."
fail=0
check() { local name="$1"; shift
  if "$@" >/dev/null 2>&1; then echo "PASS  $name"; else echo "FAIL  $name"; fail=$((fail+1)); fi; }
nbr_full() { [ "$(docker exec "$1" vtysh -c 'show ip ospf neighbor' | grep -c Full)" -ge "$2" ]; }
bgp_up()   { docker exec router_bien vtysh -c 'show bgp summary' | grep -E '^203\.0\.113\.1 ' | awk '{print $10}' | grep -Eq '^[0-9]+$'; }
ping_ok()  { docker exec "$1" ping -c 3 -W 1 "$2"; }
dns_ok()   { [ "$(docker exec may_tinh_chi_nhanh dig @192.168.20.53 web.viqora.lab +short)" = "192.168.20.10" ]; }
nx_ok()    { docker exec may_tinh_chi_nhanh dig @192.168.20.53 khongco.viqora.lab | grep -q NXDOMAIN; }
web_ok()   { [ "$(docker exec may_tinh_chi_nhanh curl -s -o /dev/null -w '%{http_code}' http://web.viqora.lab)" = "200" ]; }

check "OSPF router_tru_so co 2 neighbor Full"     nbr_full router_tru_so 2
check "OSPF router_chi_nhanh co 2 neighbor Full"     nbr_full router_chi_nhanh 2
check "OSPF router_bien co 2 neighbor Full"   nbr_full router_bien 2
check "BGP router_bien <-> router_nha_mang Established" bgp_up
check "router_chi_nhanh co default route (O E2)"     sh -c "docker exec router_chi_nhanh vtysh -c 'show ip route 0.0.0.0/0' | grep -q ospf"
check "may_tinh_chi_nhanh -> may_tinh_tru_so"                 ping_ok may_tinh_chi_nhanh 192.168.10.100
check "may_tinh_chi_nhanh -> may_chu_web"                ping_ok may_tinh_chi_nhanh 192.168.20.10
check "may_tinh_chi_nhanh -> may_chu_dns"                ping_ok may_tinh_chi_nhanh 192.168.20.53
check "may_tinh_chi_nhanh -> may_ngoai_internet (qua ISP)"    ping_ok may_tinh_chi_nhanh 198.51.100.10
check "may_tinh_tru_so -> may_ngoai_internet (qua ISP)"    ping_ok may_tinh_tru_so 198.51.100.10
check "DNS web.viqora.lab = 192.168.20.10"  dns_ok
check "DNS ten la -> NXDOMAIN"           nx_ok
check "HTTP http://web.viqora.lab = 200"    web_ok
echo "----"; [ "$fail" -eq 0 ] && echo "TAT CA PASS" || echo "$fail muc FAIL"
exit "$fail"
