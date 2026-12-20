#!/usr/bin/env bash
# test_helpers.sh – hàm dùng chung cho các script kiểm thử trong tests/.
# Không chạy trực tiếp: các script khác nạp bằng  source tests/lib/test_helpers.sh
#   bat_dau_tc TCxx "mô tả" "ten-file"  mở file bằng chứng docs/evidence/TCxx_<ten-file>.log
#   chay <lệnh…>                          chạy lệnh, ghi cả lệnh lẫn đầu ra vào file bằng chứng
#   ket_qua TCxx <0|khác 0> "tóm tắt"    ghi PASS/FAIL, cộng dồn vào biến so_fail
#   cho_den <giây> <lệnh…>               chờ tới khi lệnh trả 0, quá hạn thì trả 1
#   ghi_so_lieu tc,lan,che_do,gia_tri,don_vi   thêm một dòng vào docs/evidence/so_lieu_do.csv
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
export CLAB_LABDIR_BASE="${CLAB_LABDIR_BASE:-$HOME/clab-runtime}"
EV="${EV:-docs/evidence}"; mkdir -p "$EV"
TOPO=topology/viqora.clab.yml
CSV="$EV/so_lieu_do.csv"
[ -f "$CSV" ] || echo "tc,lan,che_do,gia_tri,don_vi,thoi_diem,commit" > "$CSV"
COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo khong-ro)
so_fail=0; tong_ket=(); CUR=/dev/null

ghi()  { echo "$*" | tee -a "$CUR"; }
chay() { ghi ""; ghi "\$ $*"; "$@" 2>&1 | tee -a "$CUR"; return "${PIPESTATUS[0]}"; }
bat_dau_tc() {
  CUR="$EV/$1_$3.log"; : > "$CUR"
  ghi "# $1 – $2"
  ghi "# thoi diem: $(date -Iseconds) | commit: $COMMIT | containerlab: $(containerlab version 2>/dev/null | awk '/version:/{print $2; exit}')"
}
ket_qua() {
  local tc="$1" rc="$2" mota="$3" kq=PASS
  [ "$rc" = 0 ] || { kq=FAIL; so_fail=$((so_fail+1)); }
  tong_ket+=("$kq  $tc  $mota"); ghi "=> $tc: $kq – $mota"
}
cho_den() { local han="$1"; shift; local t0=$SECONDS
  until "$@" >/dev/null 2>&1; do [ $((SECONDS-t0)) -ge "$han" ] && return 1; sleep 1; done; }
ghi_so_lieu() { echo "$1,$(date -Iseconds),$COMMIT" >> "$CSV"; }
in_tong_ket() {
  local f="$EV/$1"; CUR="$f"; : > "$CUR"
  ghi "# Tong ket $2 ($(date -Iseconds), commit $COMMIT)"
  local s; for s in "${tong_ket[@]}"; do ghi "$s"; done
  ghi "----"; [ "$so_fail" = 0 ] && ghi "TAT CA PASS" || ghi "$so_fail muc FAIL"
}

# Trạng thái mạng của lab
ospf_full()  { [ "$(docker exec "$1" vtysh -c 'show ip ospf neighbor json' \
                 | jq '[.neighbors[][] | select((.converged // .nbrState) | startswith("Full"))] | length')" -ge "$2" ]; }
bgp_up()     { docker exec "$1" vtysh -c 'show bgp summary json' \
                 | jq -e '[.ipv4Unicast.peers[].state] | length > 0 and all(. == "Established")' >/dev/null; }
co_tuyen()   { docker exec "$1" vtysh -c "show ip route $2 json" | jq -e 'length > 0' >/dev/null; }
lab_hoi_tu() { ospf_full router_tru_so 3 && ospf_full router_chi_nhanh 2 && ospf_full router_bien 2 \
                 && ospf_full router_chi_nhanh_2 1 && bgp_up router_bien && bgp_up router_nha_mang_2 \
                 && co_tuyen router_chi_nhanh 0.0.0.0/0 && co_tuyen router_chi_nhanh_2 0.0.0.0/0 \
                 && co_tuyen router_chi_nhanh 192.168.20.0/24; }

# Khoảng mất kết nối dài nhất (giây) từ đầu ra ping chu kỳ $2 giây: dựa trên số thứ tự icmp_seq
khoang_mat_dai_nhat() {
  grep -o 'icmp_seq=[0-9]*' "$1" | cut -d= -f2 | awk -v i="$2" '
    NR>1 { d=$1-p; if (d>m) m=d } { p=$1 } END { if (NR<2) print "NA"; else printf "%.1f\n", (m-1)*i }'
}
