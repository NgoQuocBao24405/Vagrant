#!/usr/bin/env bash
# chay_do_vtx.sh <nhan> [buoc...] – do lai cac TC tren thiet ke hien tai, luu vao dot_24_12_vtx/.
# Chay trong VM: bash docs/evidence/do_lai_tc20_26/chay_do_vtx.sh <nhan> smoke link_failure ...
#   buoc: smoke link_failure offline ram hinh tc27 link_degradation reproducibility isp_redundancy smoke_cuoi
#   khong ghi buoc: a = smoke link_failure offline ram hinh tc27; b = link_degradation reproducibility isp_redundancy smoke_cuoi
# Quy tac: bo do nhay.py chay suot (nguong 1,5 s). Mot lan chay chi hop le neu khong co dong dung hinh nao
# trong khoang [bat dau, ket thuc]. Lan khong hop le thi chay lai; moi test toi da 3 lan tinh ca cac lan
# da chay truoc do (thu muc <test>_lanN da co), ke ca lan bi bo do VM treo.
set -uo pipefail
cd /vagrant
NHAN=${1:?nhan}; shift
BUOC=("$@")
[ ${#BUOC[@]} -eq 0 ] && [ "$NHAN" = a ] && BUOC=(smoke link_failure offline ram hinh tc27)
[ ${#BUOC[@]} -eq 0 ] && [ "$NHAN" = b ] && BUOC=(link_degradation reproducibility isp_redundancy smoke_cuoi)
D=docs/evidence/do_lai_tc20_26/dot_24_12_vtx
mkdir -p $D
export CLAB_LABDIR_BASE=$HOME/clab-runtime
TH=$D/tong_hop_$NHAN.txt; : > $TH
NH=$D/nhay_gio_$NHAN.log
python3 docs/evidence/do_lai_tc20_26/nhay.py > $NH 2>&1 & NHAY=$!
trap 'kill $NHAY 2>/dev/null' EXIT
echo "$NHAN: buoc=${BUOC[*]}; bo do dung hinh pid=$NHAY (nguong 1,5 s), bat dau $(date -Iseconds)" >> $TH

hoi_tu() { ( source tests/lib/test_helpers.sh >/dev/null; cho_den "$1" lab_hoi_tu ); }

dung_hinh_trong() {
  local a=$1 b=$2 l t
  while read -r l; do
    t=$(date -d "${l%% *}" +%s 2>/dev/null) || continue
    [ "$t" -ge "$a" ] && [ "$t" -le $((b+2)) ] && echo "$l"
  done < "$NH"
}

chay_test() {
  local ten=$1; shift; local lan dir a b rc dh
  for lan in 1 2 3; do
    dir=$D/${ten}_lan$lan
    if [ -d $dir ]; then
      grep -q 'hop_le=CO' $dir/KET_QUA.txt 2>/dev/null && { echo "$ten: da co lan $lan hop le, bo qua" >> $TH; return 0; }
      continue
    fi
    mkdir -p $dir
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
  echo "$ten: het 3 lan, khong co lan hop le -> KHONG DO DUOC" >> $TH
}

dam_bao_lab() { hoi_tu 180 || { ./scripts/deploy_network.sh > $D/deploy_$1.log 2>&1; hoi_tu 180; }; }

hinh() { local f=$1; shift; echo "$1" > $D/$f; shift; local c; for c in "$@"; do echo "\$ $c" >> $D/$f; bash -c "$c" >> $D/$f 2>&1; echo >> $D/$f; done; }

t0=$(date +%s.%N)
./scripts/deploy_network.sh > $D/deploy_$NHAN.log 2>&1; rc=$?
hoi_tu 180; echo "deploy rc=$rc hoi_tu rc=$? giay_tu_dau_deploy=$(echo "$(date +%s.%N) - $t0" | bc)" >> $TH

for b in "${BUOC[@]}"; do
  echo "-- buoc $b $(date -Iseconds)" >> $TH
  case $b in
  smoke) chay_test smoke ./tests/test_smoke.sh ;;
  link_failure) chay_test link_failure ./tests/test_link_failure.sh; dam_bao_lab sau_tc20 ;;
  offline) chay_test offline "./scripts/export_offline_images.sh && ./tests/test_offline_deploy.sh"; dam_bao_lab sau_offline ;;
  ram) dam_bao_lab truoc_ram; sleep 60
    { echo "# RAM luc lab on dinh"
      docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.CPUPerc}}'
      docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' | grep -vE '^edgeshark|packetflix|ghostwire' | awk '{
        v=$2; u=v; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",v);
        if (u=="GiB") v*=1024; else if (u=="KiB"||u=="kB") v/=1024; else if (u=="B") v/=1048576;
        s+=v; n++ } END { printf "So container lab: %d; tong RAM: %.0f MiB\n", n, s }'
      free -m; echo "vCPU: $(nproc)"; } > $D/ram_on_dinh.txt 2>&1 ;;
  hinh) dam_bao_lab truoc_hinh
    hinh HINH_39_deploy.txt "# HINH 3.9 - Lab Viqora sau khi trien khai" \
      "sudo containerlab inspect -t topology/viqora.clab.yml" "docker exec switch_may_chu bridge vlan show"
    hinh HINH_311_ospf.txt "# HINH 3.11 - OSPF" \
      'docker exec router_chi_nhanh_2 vtysh -c "show ip ospf neighbor" -c "show ip route ospf"' \
      'docker exec router_chi_nhanh vtysh -c "show ip ospf neighbor" -c "show ip route ospf"'
    hinh HINH_bgp.txt "# BGP router_bien" \
      'docker exec router_bien vtysh -c "show bgp ipv4 unicast summary" -c "show bgp ipv4 unicast"'
    hinh HINH_vlan.txt "# VLAN switch_tru_so" "docker exec switch_tru_so bridge vlan show" ;;
  tc27) # quet bo bang chung chinh (EV mac dinh); tep goc trong docs/evidence duoc tra lai sau do
    a=$(date +%s); mkdir -p $D/evidence_coverage_lan1
    ./tests/test_evidence_coverage.sh > $D/evidence_coverage_lan1/chay.log 2>&1; rc=$?
    b2=$(date +%s); dh=$(dung_hinh_trong $a $b2)
    cp docs/evidence/TC27_bo_bang_chung.log $D/evidence_coverage_lan1/ 2>/dev/null
    git checkout -- docs/evidence/TC27_bo_bang_chung.log docs/evidence/so_lieu_do.csv 2>/dev/null
    echo "evidence_coverage lan 1 rc=$rc giay=$((b2-a)) hop_le=$([ -z "$dh" ] && echo CO || echo KHONG)" >> $TH ;;
  link_degradation) chay_test link_degradation ./tests/test_link_degradation.sh; dam_bao_lab sau_tc22 ;;
  reproducibility) chay_test reproducibility ./tests/test_reproducibility.sh; dam_bao_lab sau_tai_lap ;;
  isp_redundancy) chay_test isp_redundancy ./tests/test_isp_redundancy.sh; dam_bao_lab sau_isp ;;
  smoke_cuoi) chay_test smoke_cuoi ./tests/test_smoke.sh ;;
  *) echo "buoc la: $b" >> $TH ;;
  esac
done

echo "--- dung hinh (toan bo $NHAN):" >> $TH; cat $NH >> $TH
echo "xong $(date -Iseconds)" >> $TH
echo XONG > $D/XONG_$NHAN
