#!/usr/bin/env bash
# test_packet_capture.sh – TC23: bắt gói tin thật trên dây của lab, lưu .pcap để mở bằng Wireshark.
#   TC23_ospf.pcap      router_tru_so eth2 (OSPF Hello, giao thức IP 89, tới 224.0.0.5)
#   TC23_bgp.pcap       router_bien eth3 (phiên BGP TCP 179 được dựng lại sau clear bgp)
#   TC23_dns_http.pcap  router_tru_so eth3.20 (VLAN 20 máy chủ: truy vấn DNS và HTTP GET từ chi nhánh tới máy chủ)
# Mở trên Windows: D:\...\docs\evidence\TC23_*.pcap bằng Wireshark (lọc: ospf, bgp, dns || http)
set -uo pipefail
# grep doc het dau ra (khong dung grep -q): grep -q thoat som lam tcpdump nhan SIGPIPE, pipefail bien thanh loi gia
source "$(dirname "$0")/lib/test_helpers.sh"
command -v tcpdump >/dev/null || sudo apt-get install -y -q tcpdump >/dev/null
cho_den 120 lab_hoi_tu || { echo "Lab chua hoi tu" >&2; exit 1; }
bat() { # bat <node> <iface> <tệp> <bộ lọc> <giây> <lệnh tạo lưu lượng>
  sudo timeout "$5" ip netns exec "$1" tcpdump -U -nni "$2" -w "$EV/$3" $4 >/dev/null 2>&1 &
  local pid=$!; sleep 2; eval "$6" >/dev/null 2>&1; wait "$pid"
  ghi ""; ghi "== $3 ($1 $2, loc: $4)"; sudo tcpdump -nn -r "$EV/$3" 2>/dev/null | head -12 | tee -a "$CUR"
  ghi "so goi: $(sudo tcpdump -nn -r "$EV/$3" 2>/dev/null | wc -l)"
}
bat_dau_tc TC23 "Bat goi tin OSPF, BGP, DNS, HTTP tren cac day cua lab" bat_goi_tin
ok=0
bat router_tru_so eth2 TC23_ospf.pcap "proto 89" 25 "true"
sudo tcpdump -nn -r "$EV/TC23_ospf.pcap" 2>/dev/null | grep 'OSPFv2, Hello' >/dev/null || ok=1
bat router_bien eth3 TC23_bgp.pcap "tcp port 179" 20 "docker exec router_bien vtysh -c 'clear bgp 203.0.113.1'"
sudo tcpdump -nn -r "$EV/TC23_bgp.pcap" 2>/dev/null | grep '\.179' >/dev/null || ok=1
bat router_tru_so eth3.20 TC23_dns_http.pcap "port 53 or port 80" 12 \
  "docker exec may_tinh_chi_nhanh dig web.viqora.lab +short; docker exec may_tinh_chi_nhanh curl -s -o /dev/null http://web.viqora.lab"
sudo tcpdump -nn -r "$EV/TC23_dns_http.pcap" 2>/dev/null | grep 'A? web.viqora.lab' >/dev/null || ok=1
sudo tcpdump -nn -A -r "$EV/TC23_dns_http.pcap" 2>/dev/null | grep 'GET / HTTP/1.1' >/dev/null || ok=1
sudo chown "$(id -u):$(id -g)" "$EV"/TC23_*.pcap 2>/dev/null || true
cho_den 90 lab_hoi_tu
ket_qua TC23 $ok "pcap co OSPF Hello, phien BGP (TCP 179), truy van DNS web.viqora.lab va HTTP GET"
in_tong_ket TC23_tong_ket.log "bat goi tin"
exit "$so_fail"
