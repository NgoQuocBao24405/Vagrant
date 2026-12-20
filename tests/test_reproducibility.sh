#!/usr/bin/env bash
# test_reproducibility.sh – TC25 và phần tài nguyên của TC26.
#   TC25  3 chu kỳ liên tiếp: destroy_network.sh -> deploy_network.sh (đo thời gian, NFR02) -> test_network_functions.sh (NFR04)
#   TC26  RAM/CPU của các container lab (docker stats) và của máy ảo (free -m) – NFR03
#   cd /vagrant && ./tests/test_reproducibility.sh       (khoảng 5 phút)
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
SO_CHU_KY="${SO_CHU_KY:-3}"

bat_dau_tc TC25 "Tai lap: $SO_CHU_KY chu ky go lab -> dung lab -> kiem thu chuc nang" tai_lap_3_chu_ky
ok=0; dat=0
for i in $(seq 1 "$SO_CHU_KY"); do
  ghi ""; ghi "## Chu ky $i"
  ./scripts/destroy_network.sh >/dev/null 2>&1
  t0=$(date +%s.%N)
  ./scripts/deploy_network.sh > "$EV/TC25_dung_lab_chu_ky$i.log" 2>&1; rc_dung=$?
  cho_den 120 lab_hoi_tu
  t=$(echo "$(date +%s.%N) - $t0" | bc | xargs printf '%.1f')
  ghi "  dung-lab + hoi tu OSPF/BGP: ${t} s (exit $rc_dung)"
  ghi_so_lieu "NFR02,$i,dung-lab-den-hoi-tu,$t,s"
  BO_QUA_TC15=1 EV="$EV/chu_ky$i" ./tests/test_network_functions.sh > "$EV/TC25_kiem_thu_chu_ky$i.log" 2>&1; rc=$?
  tail -8 "$EV/TC25_kiem_thu_chu_ky$i.log" | tee -a "$CUR"
  ghi_so_lieu "NFR04,$i,so-muc-fail,$rc,muc"
  if [ "$rc_dung" = 0 ] && [ "$rc" = 0 ]; then dat=$((dat+1)); else ok=1; fi
  awk -v t="$t" 'BEGIN{exit !(t<=180)}' || ok=1
done
rm -rf "$EV"/chu_ky[0-9]* 2>/dev/null
ket_qua TC25 $ok "$dat/$SO_CHU_KY chu ky dat 100%; thoi gian dung lab den hoi tu <= 180 s (NFR02, NFR04)"

bat_dau_tc TC26 "Tai nguyen: RAM/CPU cac container lab va may ao" tai_nguyen
ok=0
sleep 20   # để lab ổn định sau khi dựng
chay docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.CPUPerc}}'
tong=$(docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' | grep -vE '^edgeshark|packetflix|ghostwire' | awk '{
  v=$2; u=v; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",v);
  if (u=="GiB") v*=1024; else if (u=="KiB"||u=="kB") v/=1024; else if (u=="B") v/=1048576;
  s+=v } END { printf "%.0f", s }')
ghi "Tong RAM cac container lab: ${tong} MiB"
chay free -m
chay nproc
ghi_so_lieu "NFR03,1,ram-container-lab,$tong,MiB"
ghi_so_lieu "NFR03,1,ram-may-ao-da-dung,$(free -m | awk '/Mem:/{print $3}'),MiB"
[ "$tong" -le 3072 ] || ok=1
ket_qua TC26 $ok "tong RAM container lab ${tong} MiB (chi tieu <= 3072 MiB, NFR03)"

in_tong_ket TC25_26_tong_ket.log "tai lap va tai nguyen"
exit "$so_fail"
