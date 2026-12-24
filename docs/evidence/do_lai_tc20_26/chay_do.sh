#!/usr/bin/env bash
# chay_do.sh – do lai TC20-22, TC25-27 tren thiet ke hien tai. Chay trong VM: bash docs/evidence/do_lai_tc20_26/chay_do.sh
set -uo pipefail
cd /vagrant
D=docs/evidence/do_lai_tc20_26
export EV=$D CLAB_LABDIR_BASE=$HOME/clab-runtime
TH=$D/tong_hop.txt; : > $TH
python3 $D/nhay.py > $D/nhay_gio.log 2>&1 & NHAY=$!
echo "bo do dung hinh pid=$NHAY (nguong 1,5 s)" >> $TH

lan_chay() {  # lan_chay <ten> <lenh...>: chay, ghi rc/thoi gian vao tong_hop.txt
  local ten=$1; shift; local t0 b rc
  b=$(date -Iseconds); t0=$(date +%s.%N)
  "$@" > $D/$ten.log 2>&1; rc=$?
  echo "$ten rc=$rc sec=$(echo "$(date +%s.%N) - $t0" | bc) bat_dau=$b ket_thuc=$(date -Iseconds)" >> $TH
  return $rc
}
buoc() {  # buoc <ten> <lenh...>: FAIL thi cat bang chung lan 1 vao lan1_<ten>/ va chay lai dung 1 lan
  local ten=$1; shift; local truoc f
  truoc=$(ls -A $D)
  lan_chay "$ten" "$@" && return 0
  mkdir -p $D/lan1_$ten
  for f in $(ls -A $D); do   # tep moi cua lan 1 (va log $ten.log) chuyen vao lan1_<ten>/
    case "$f" in so_lieu_do.csv|tong_hop.txt|nhay_gio.log|lan1_*) continue;; esac
    if [ "$f" = "$ten.log" ] || ! grep -qxF "$f" <<<"$truoc"; then mv "$D/$f" $D/lan1_$ten/; fi
  done
  echo "$ten: lan 1 FAIL -> bang chung lan 1 o lan1_$ten/, chay lai lan 2" >> $TH
  lan_chay "$ten" "$@"
}

# Deploy + thoi diem OSPF/BGP hoi tu (lab_hoi_tu trong tests/lib/test_helpers.sh)
t0=$(date +%s.%N)
lan_chay deploy ./scripts/deploy_network.sh
( source tests/lib/test_helpers.sh; cho_den 180 lab_hoi_tu; echo "hoi_tu rc=$? sec_tu_dau_deploy=$(echo "$(date +%s.%N) - $t0" | bc) luc=$(date -Iseconds)" >> $TH )
buoc smoke ./tests/test_smoke.sh
buoc link_failure ./tests/test_link_failure.sh
buoc link_degradation ./tests/test_link_degradation.sh
buoc reproducibility ./tests/test_reproducibility.sh
buoc export_offline ./scripts/export_offline_images.sh
buoc offline_deploy ./tests/test_offline_deploy.sh
( source tests/lib/test_helpers.sh; cho_den 180 lab_hoi_tu; echo "hoi_tu_sau_offline rc=$? luc=$(date -Iseconds)" >> $TH )
buoc smoke_cuoi ./tests/test_smoke.sh

# RAM luc lab on dinh (16 container lab, bo edgeshark)
sleep 60
{ echo "# RAM luc lab on dinh $(date -Iseconds)"
  docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.CPUPerc}}'
  docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' | grep -vE '^edgeshark|packetflix|ghostwire' | awk '{
    v=$2; u=v; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",v);
    if (u=="GiB") v*=1024; else if (u=="KiB"||u=="kB") v/=1024; else if (u=="B") v/=1048576;
    s+=v; n++ } END { printf "So container lab: %d; tong RAM: %.0f MiB\n", n, s }'
  free -m; nproc; } > $D/ram_on_dinh.txt 2>&1

# Anh chup trang thai (tep van ban)
hinh() { local f=$1; shift; echo "$1" > $D/$f; shift; local c; for c in "$@"; do echo "\$ $c" >> $D/$f; bash -c "$c" >> $D/$f 2>&1; echo >> $D/$f; done; }
hinh HINH_39_deploy.txt "# HINH 3.9 - Lab Viqora sau khi trien khai ($(date -Iseconds))" \
  "containerlab inspect -t topology/viqora.clab.yml" "docker exec switch_may_chu bridge vlan show"
hinh HINH_311_ospf.txt "# HINH 3.11 - OSPF ($(date -Iseconds))" \
  'docker exec router_chi_nhanh_2 vtysh -c "show ip ospf neighbor" -c "show ip route ospf"' \
  'docker exec router_chi_nhanh vtysh -c "show ip ospf neighbor" -c "show ip route ospf"'
hinh HINH_bgp.txt "# BGP router_bien ($(date -Iseconds))" \
  'docker exec router_bien vtysh -c "show bgp ipv4 unicast summary" -c "show bgp ipv4 unicast"'
hinh HINH_vlan.txt "# VLAN switch_tru_so ($(date -Iseconds))" "docker exec switch_tru_so bridge vlan show"

kill $NHAY
echo "--- dung hinh:" >> $TH; cat $D/nhay_gio.log >> $TH
echo XONG > $D/XONG
