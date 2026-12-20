#!/usr/bin/env bash
# test_smoke.sh – kiểm tra nhanh (khoảng 15 giây) hạ tầng mạng Viqora ngay sau khi triển khai.
# Mỗi mục in PASS/FAIL. Exit code = số mục FAIL (0 = tất cả PASS).
#   cd /vagrant && ./scripts/deploy_network.sh && ./tests/test_smoke.sh
cd "$(dirname "$0")/.."
fail=0
check() { local name="$1"; shift
  if "$@" >/dev/null 2>&1; then echo "PASS  $name"; else echo "FAIL  $name"; fail=$((fail+1)); fi; }
nbr_full() { [ "$(docker exec "$1" vtysh -c 'show ip ospf neighbor' | grep -c Full)" -ge "$2" ]; }
bgp_est()  { [ "$(docker exec router_bien vtysh -c 'show bgp summary json' | jq '[.ipv4Unicast.peers[] | select(.state=="Established")] | length')" = 2 ]; }
ping_ok()  { docker exec "$1" ping -c 3 -W 1 "$2"; }
dns_ok()   { [ "$(docker exec may_tinh_chi_nhanh dig @192.168.20.53 web.viqora.lab +short)" = "192.168.20.10" ]; }
nx_ok()    { docker exec may_tinh_chi_nhanh dig @192.168.20.53 khongco.viqora.lab | grep -q NXDOMAIN; }
web_ok()   { [ "$(docker exec may_tinh_chi_nhanh curl -s -o /dev/null -w '%{http_code}' http://web.viqora.lab)" = "200" ]; }

check "OSPF router_tru_so co 3 lang gieng Full (area 0/1/2)"   nbr_full router_tru_so 3
check "OSPF router_chi_nhanh co 2 lang gieng Full"             nbr_full router_chi_nhanh 2
check "OSPF router_bien co 2 lang gieng Full"                  nbr_full router_bien 2
check "OSPF router_chi_nhanh_2 co 1 lang gieng Full"           nbr_full router_chi_nhanh_2 1
check "BGP router_bien Established voi 2 nha mang"             bgp_est
check "router_chi_nhanh co default route (O E2)"               sh -c "docker exec router_chi_nhanh vtysh -c 'show ip route 0.0.0.0/0' | grep -q ospf"
check "may_ke_toan (VLAN 10) -> may_kinh_doanh (VLAN 11)"      ping_ok may_ke_toan 192.168.11.100
check "may_ky_thuat (VLAN 12) -> may_chu_web"                  ping_ok may_ky_thuat 192.168.20.10
check "may_tinh_chi_nhanh -> may_ke_toan"                      ping_ok may_tinh_chi_nhanh 192.168.10.100
check "may_tinh_chi_nhanh_2 -> may_chu_dns"                    ping_ok may_tinh_chi_nhanh_2 192.168.20.53
check "may_tinh_chi_nhanh -> may_ngoai_internet (qua nha mang)" ping_ok may_tinh_chi_nhanh 198.51.100.10
check "may_ke_toan -> may_ngoai_internet (qua nha mang)"       ping_ok may_ke_toan 198.51.100.10
check "DNS web.viqora.lab = 192.168.20.10"                     dns_ok
check "DNS ten la -> NXDOMAIN"                                 nx_ok
check "HTTP http://web.viqora.lab = 200"                       web_ok
echo "----"; [ "$fail" -eq 0 ] && echo "TAT CA PASS" || echo "$fail muc FAIL"
exit "$fail"
