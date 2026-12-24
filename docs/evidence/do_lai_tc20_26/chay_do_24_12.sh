#!/usr/bin/env bash
# chay_do_24_12.sh – do not TC20/21, TC22, TC25(+RAM), TC26 offline, TC27 tren thiet ke hien tai (24/12/2026).
# Chay trong VM: bash docs/evidence/do_lai_tc20_26/chay_do_24_12.sh
# Quy tac: bo do nhay.py chay suot (nguong 1,5 s). Mot lan chay chi hop le neu khong co dong dung hinh nao
# trong khoang [bat dau, ket thuc] cua lan do. Lan khong hop le thi chay lai, toi da 3 lan moi test.
# Moi lan chay mot thu muc rieng: dot_24_12/<test>_lan<N>/ (EV tro vao do), giu ca lan FAIL va lan dung hinh.
set -uo pipefail
cd /vagrant
D=docs/evidence/do_lai_tc20_26/dot_24_12
mkdir -p $D
export CLAB_LABDIR_BASE=$HOME/clab-runtime
TH=$D/tong_hop.txt; : > $TH
NH=$D/nhay_gio.log
python3 docs/evidence/do_lai_tc20_26/nhay.py > $NH 2>&1 & NHAY=$!
echo "bo do dung hinh pid=$NHAY (nguong 1,5 s), bat dau $(date -Iseconds)" >> $TH

hoi_tu() { ( source tests/lib/test_helpers.sh >/dev/null; cho_den "$1" lab_hoi_tu ); }

# dung_hinh_trong <epoch bat dau> <epoch ket thuc>: in cac dong dung hinh trong khoang (co dem 2 s sau ket thuc)
dung_hinh_trong() {
  local a=$1 b=$2 l t
  while read -r l; do
    t=$(date -d "${l%% *}" +%s 2>/dev/null) || continue
    [ "$t" -ge "$a" ] && [ "$t" -le $((b+2)) ] && echo "$l"
  done < "$NH"
}

# chay_test <ten> <lenh...>: toi da 3 lan, dung khi co lan hop le
chay_test() {
  local ten=$1; shift; local lan dir a b rc dh
  for lan in 1 2 3; do
    dir=$D/${ten}_lan$lan; mkdir -p $dir
    if ! hoi_tu 5; then
      echo "$ten lan $lan: lab chua hoi tu truoc khi chay -> deploy lai" >> $TH
      ./scripts/deploy_network.sh > $dir/deploy_truoc.log 2>&1; hoi_tu 180
    fi
    a=$(date +%s); echo "bat_dau=$(date -Iseconds)" > $dir/KET_QUA.txt
    EV=$dir bash -c "$*" > $dir/chay.log 2>&1; rc=$?
    b=$(date +%s)
    dh=$(dung_hinh_trong $a $b)
    { echo "ket_thuc=$(date -Iseconds)"; echo "rc=$rc"; echo "giay=$((b-a))"
      if [ -z "$dh" ]; then echo "hop_le=CO"; else echo "hop_le=KHONG (may ao dung hinh)"; echo "$dh"; fi
    } >> $dir/KET_QUA.txt
    echo "$ten lan $lan rc=$rc giay=$((b-a)) hop_le=$([ -z "$dh" ] && echo CO || echo KHONG) $(echo $dh | tr '\n' ' ')" >> $TH
    [ -z "$dh" ] && return 0
  done
  echo "$ten: 3 lan deu co dung hinh -> KHONG DO DUOC" >> $TH
}

# Deploy + hoi tu
t0=$(date +%s.%N)
./scripts/deploy_network.sh > $D/deploy.log 2>&1; rc=$?
hoi_tu 180; echo "deploy rc=$rc hoi_tu rc=$? sec_tu_dau_deploy=$(echo "$(date +%s.%N) - $t0" | bc)" >> $TH

chay_test smoke ./tests/test_smoke.sh
chay_test link_failure ./tests/test_link_failure.sh
chay_test link_degradation ./tests/test_link_degradation.sh
chay_test offline "./scripts/export_offline_images.sh && ./tests/test_offline_deploy.sh"
hoi_tu 180 || { ./scripts/deploy_network.sh > $D/deploy_sau_offline.log 2>&1; hoi_tu 180; }
chay_test reproducibility ./tests/test_reproducibility.sh   # dai nhat (~30 phut/lan) nen de sau
hoi_tu 180 || { ./scripts/deploy_network.sh > $D/deploy_sau_tai_lap.log 2>&1; hoi_tu 180; }
chay_test smoke_cuoi ./tests/test_smoke.sh

# RAM luc lab on dinh
sleep 60
{ echo "# RAM luc lab on dinh $(date -Iseconds)"
  docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.CPUPerc}}'
  docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' | grep -vE '^edgeshark|packetflix|ghostwire' | awk '{
    v=$2; u=v; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",v);
    if (u=="GiB") v*=1024; else if (u=="KiB"||u=="kB") v/=1024; else if (u=="B") v/=1048576;
    s+=v; n++ } END { printf "So container lab: %d; tong RAM: %.0f MiB\n", n, s }'
  free -m; nproc; } > $D/ram_on_dinh.txt 2>&1

# Tep van ban trang thai (HINH_*)
H=docs/evidence/do_lai_tc20_26
hinh() { local f=$1; shift; echo "$1" > $H/$f; shift; local c; for c in "$@"; do echo "\$ $c" >> $H/$f; bash -c "$c" >> $H/$f 2>&1; echo >> $H/$f; done; }
hinh HINH_39_deploy.txt "# HINH 3.9 - Lab Viqora sau khi trien khai ($(date -Iseconds))" \
  "sudo containerlab inspect -t topology/viqora.clab.yml" "docker exec switch_may_chu bridge vlan show"
hinh HINH_311_ospf.txt "# HINH 3.11 - OSPF ($(date -Iseconds))" \
  'docker exec router_chi_nhanh_2 vtysh -c "show ip ospf neighbor" -c "show ip route ospf"' \
  'docker exec router_chi_nhanh vtysh -c "show ip ospf neighbor" -c "show ip route ospf"'
hinh HINH_bgp.txt "# BGP router_bien ($(date -Iseconds))" \
  'docker exec router_bien vtysh -c "show bgp ipv4 unicast summary" -c "show bgp ipv4 unicast"'
hinh HINH_vlan.txt "# VLAN switch_tru_so ($(date -Iseconds))" "docker exec switch_tru_so bridge vlan show"

# TC27 quet bo bang chung chinh docs/evidence (EV mac dinh); log TC27 moi chuyen vao thu muc lan chay,
# tep goc trong docs/evidence duoc tra lai sau do (git checkout) de khong ghi de bang chung cu.
a=$(date +%s); mkdir -p $D/evidence_coverage_lan1
./tests/test_evidence_coverage.sh > $D/evidence_coverage_lan1/chay.log 2>&1; rc=$?
b=$(date +%s); dh=$(dung_hinh_trong $a $b)
cp docs/evidence/TC27_bo_bang_chung.log $D/evidence_coverage_lan1/
git checkout -- docs/evidence/TC27_bo_bang_chung.log docs/evidence/so_lieu_do.csv 2>/dev/null
echo "evidence_coverage lan 1 rc=$rc giay=$((b-a)) hop_le=$([ -z "$dh" ] && echo CO || echo KHONG)" >> $TH

kill $NHAY
echo "--- dung hinh (toan bo):" >> $TH; cat $NH >> $TH
echo "xong $(date -Iseconds)" >> $TH
echo XONG > $D/XONG
