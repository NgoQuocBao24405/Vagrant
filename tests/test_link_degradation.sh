#!/usr/bin/env bash
# test_link_degradation.sh – TC22: làm xấu dây day_bien_nha_mang (router_bien eth3) bằng netem và đo lại.
#   1) đo nền: ping 100 gói + iperf3 10 s từ may_tinh_chi_nhanh tới may_ngoai_internet
#   2) netem --delay 50ms --jitter 10ms --loss 5  -> đo lại ping
#   3) netem --rate 1000 (kbit/s)                  -> đo lại iperf3
# Mỗi lần gọi "netem set" áp lại TOÀN BỘ tham số; gọi không cờ = gỡ hết suy giảm.
#   cd /vagrant && ./tests/test_link_degradation.sh      (khoảng 2 phút)
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
PC=may_tinh_chi_nhanh; DICH=198.51.100.10; R=router_bien; IF=eth3
cho_den 120 lab_hoi_tu || { echo "Lab chua hoi tu" >&2; exit 1; }
docker exec may_ngoai_internet sh -c 'pgrep iperf3 >/dev/null || iperf3 -s -D'

do_ping() { # in "rtt_tb mat_goi"
  local out; out=$(docker exec "$PC" ping -c 100 -i 0.2 -W 1 "$DICH" 2>&1 | tail -2)
  echo "$out" >> "$CUR"
  local mat tb; mat=$(echo "$out" | grep -oE '[0-9.]+% packet loss' | cut -d% -f1)
  tb=$(echo "$out" | awk -F'/' '/rtt|round-trip/{print $5}')
  echo "${tb:-NA} ${mat:-NA}"; }
do_iperf() { docker exec "$PC" iperf3 -c "$DICH" -t 10 -J 2>/dev/null | tee "$EV/TC22_iperf_$1.json" \
             | jq -r '(.end.sum_received.bits_per_second // 0) / 1000000 | . * 100 | round / 100'; }

bat_dau_tc TC22 "Suy giam lien ket day_bien_nha_mang bang netem: tre, jitter, mat goi, gioi han bang thong" suy_giam
ok=0
containerlab tools netem set -n $R -i $IF >/dev/null
read -r rtt0 mat0 <<<"$(do_ping)"; bw0=$(do_iperf nen)
ghi "Nen:        RTT tb ${rtt0} ms, mat ${mat0}%, thong luong ${bw0} Mbit/s"
chay containerlab tools netem set -n $R -i $IF --delay 50ms --jitter 10ms --loss 5
chay containerlab tools netem show -n $R
read -r rtt1 mat1 <<<"$(do_ping)"
ghi "Suy giam:   RTT tb ${rtt1} ms, mat ${mat1}%"
chay containerlab tools netem set -n $R -i $IF --rate 1000
bw1=$(do_iperf gioi_han); ghi "Gioi han 1000 kbit/s: thong luong ${bw1} Mbit/s"
chay containerlab tools netem set -n $R -i $IF
read -r rtt2 mat2 <<<"$(do_ping)"; ghi "Sau khi go: RTT tb ${rtt2} ms, mat ${mat2}%"
for x in "TC22,1,nen-rtt,$rtt0,ms" "TC22,1,nen-mat-goi,$mat0,%" "TC22,1,nen-thong-luong,$bw0,Mbit/s" \
         "TC22,1,suy_giam-rtt,$rtt1,ms" "TC22,1,suy_giam-mat-goi,$mat1,%" "TC22,1,gioi_han-thong-luong,$bw1,Mbit/s" \
         "TC22,1,sau-go-rtt,$rtt2,ms"; do ghi_so_lieu "$x"; done
awk -v a="$rtt0" -v b="$rtt1" 'BEGIN{d=b-a; exit !(d>=35 && d<=65)}' || ok=1
awk -v m="$mat1" 'BEGIN{exit !(m>=1 && m<=12)}' || ok=1
awk -v w="$bw1" 'BEGIN{exit !(w>0 && w<=1.1)}' || ok=1
ket_qua TC22 $ok "RTT tang ~50 ms (${rtt0} -> ${rtt1}); mat goi ${mat1}% (~5%); thong luong ${bw0} -> ${bw1} Mbit/s"
in_tong_ket TC22_tong_ket.log "suy giam lien ket"
exit "$so_fail"
