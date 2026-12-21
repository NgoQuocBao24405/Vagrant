#!/usr/bin/env bash
# simulate_link_failover.sh – mô phỏng "rút dây" day_tru_so_chi_nhanh (router_chi_nhanh eth1) để thấy OSPF
# tự chuyển sang đường dự phòng qua router_bien, rồi "cắm lại".
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./scripts/simulate_link_failover.sh
#   -b : chạy TỪNG BƯỚC (nhấn Enter trước mỗi thao tác)     -v : in thêm output gốc của router
#   Trước:   may_tinh_chi_nhanh -> router_chi_nhanh -> router_tru_so -> may_chu_web
#   Rút dây: may_tinh_chi_nhanh -> router_chi_nhanh -> router_bien -> router_tru_so -> may_chu_web
set -euo pipefail
cd "$(dirname "$0")/.."
ROUTER=router_chi_nhanh; IFACE=eth1; PC=may_tinh_chi_nhanh; DICH=192.168.20.10
export LC_ALL=C.UTF-8   # để đếm đúng số ký tự tiếng Việt khi căn lề
CHI_TIET=0; TUNG_BUOC=0; DAY_DUT=0
for a in "$@"; do case "$a" in -v) CHI_TIET=1;; -b) TUNG_BUOC=1;; esac; done

# ---- màu ----
B=$'\e[1m'; X=$'\e[32m'; D=$'\e[31m'; V=$'\e[33m'; C=$'\e[36m'; M=$'\e[2m'; R=$'\e[0m'

# ---- đổi địa chỉ IP / router-id thành tên dễ hiểu ----
ten() {
  case "$1" in
    192.168.30.1)          echo "router_chi_nhanh" ;;
    10.0.0.5|10.0.0.1|10.255.0.1) echo "router_tru_so" ;;
    10.0.0.10|10.255.0.3)  echo "router_bien" ;;
    10.255.0.2)            echo "router_chi_nhanh" ;;
    192.168.20.10)         echo "may_chu_web" ;;
    *)                     echo "$1" ;;
  esac
}

pad()   { local s="$1" w="$2" n; n=$(( w - ${#s} )); [ "$n" -lt 0 ] && n=0; printf "%s%*s" "$s" "$n" ""; }
khung() { echo; echo "${B}${C}┌──────────────────────────────────────────────────────────────┐${R}";
          echo "${B}${C}│${R} ${B}$(pad "$1" 60)${R} ${B}${C}│${R}";
          if [ -n "${2:-}" ]; then echo "${B}${C}│${R} ${M}$(pad "$2" 60)${R} ${B}${C}│${R}"; fi
          echo "${B}${C}└──────────────────────────────────────────────────────────────┘${R}"; }
dong()  { echo "  $(pad "$1" 22) $2"; }
hang()  { echo "  $(pad "$1" 15) $(pad "$2" 17) $(pad "$3" 7) $(pad "$4" 9) $(pad "$5" 9) $6"; }

vty() { printf '%s\n' "$@" | ssh "$ROUTER" >/dev/null; }   # nhiều lệnh vtysh qua ssh

# Lưu kết quả từng bước để in bảng so sánh cuối
declare -A KQ_DUONG KQ_CHANG KQ_METRIC KQ_HX KQ_WEB

xem() { # xem <so-buoc>
  local n="$1" route nb tr hop metric duong hx web
  route=$(ssh "$ROUTER" "show ip route 192.168.20.0/24")
  nb=$(ssh "$ROUTER" "show ip ospf neighbor")
  tr=$(docker exec "$PC" traceroute -n -w 1 -q 1 "$DICH" 2>/dev/null | awk 'NR>1{print $2}' || true)
  hop=$(echo "$route" | grep -oE '\* [0-9.]+' | head -1 | cut -c3- || true)
  metric=$(echo "$route" | grep -oE 'metric [0-9]+' | head -1 | awk '{print $2}' || true)

  duong="$PC"; local so=0
  for ip in $tr; do duong="$duong → $(ten "$ip")"; so=$((so+1)); done
  hx=$(echo "$nb" | awk '/Full/{print $1}' | while read -r id; do printf "%s ✔  " "$(ten "$id")"; done)
  if [ "$(docker exec "$PC" curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://web.viqora.lab)" = 200 ]; then
       web="${X}VÀO ĐƯỢC ✔${R}"; KQ_WEB[$n]="✔"; else web="${D}KHÔNG VÀO ĐƯỢC ✘${R}"; KQ_WEB[$n]="✘"; fi

  dong "Hàng xóm OSPF:"     "${X}${hx:-không có}${R}"
  dong "Lối ra tới web:"    "$(ten "$hop") ${M}($hop)${R}"
  dong "Chi phí (metric):"  "${V}${metric}${R}  ${M}(càng nhỏ = đường càng ngắn)${R}"
  dong "Đường đi thật:"     "${B}${duong}${R}"
  dong "Số chặng:"          "$so"
  dong "Mở web.viqora.lab:" "$web"

  KQ_DUONG[$n]="$(ten "$hop")"; KQ_DUONG_HT="${KQ_DUONG[$n]}"; so_do; KQ_CHANG[$n]="$so"; KQ_METRIC[$n]="$metric"
  KQ_HX[$n]="$(echo "$nb" | grep -c Full || true)"

  if [ "$CHI_TIET" = 1 ]; then
    echo; echo "${M}  --- output gốc ---"
    echo "$route" | grep -E 'Routing entry|via' | sed 's/^/  /'
    echo "$nb" | sed '/^$/d;s/^/  /'
    printf "%s" "${R}"
  fi
}

cho() { # cho <mô tả> <lệnh kiểm tra>
  local t0; t0=$(date +%s); printf "  ${V}⏳ %s${R}" "$1"
  for _ in $(seq 1 60); do
    if eval "$2" >/dev/null 2>&1; then printf "  ${X}xong sau %s giây${R}\n\n" "$(( $(date +%s)-t0 ))"; return 0; fi
    printf "."; sleep 1
  done
  echo " ${D}quá 60 giây vẫn chưa thấy!${R}"; return 1
}

theo_doi() { # in từng trạng thái OSPF của router_tru_so (10.255.0.1) mỗi khi nó đổi, tới khi đường quay về 10.0.0.5
  local t0 cu="" moi t; t0=$(date +%s)
  echo "  ${V}Theo dõi router_chi_nhanh làm quen lại với router_tru_so (mỗi giây hỏi 1 lần):${R}"
  for _ in $(seq 1 60); do
    t=$(( $(date +%s)-t0 ))
    moi=$(ssh "$ROUTER" "show ip ospf neighbor" | awk '$1=="10.255.0.1"{split($3,a,"/"); print a[1]}' || true)
    [ -z "$moi" ] && moi="(chưa thấy – đang chờ gói Hello)"
    if [ "$moi" != "$cu" ]; then
      case "$moi" in
        Init)     mo="nhận được Hello của bên kia" ;;
        2-Way)    mo="hai bên đã thấy nhau trong gói Hello" ;;
        ExStart)  mo="thỏa thuận ai gửi bản đồ trước" ;;
        Exchange) mo="trao đổi mục lục bản đồ mạng" ;;
        Loading)  mo="tải phần bản đồ còn thiếu" ;;
        Full)     mo="bản đồ giống nhau – đã là hàng xóm đầy đủ" ;;
        *)        mo="" ;;
      esac
      printf "    %3s giây: ${B}%s${R} ${M}%s${R}\n" "$t" "$moi" "$mo"; cu="$moi"
    fi
    if ssh "$ROUTER" 'show ip route 192.168.20.0/24' | grep -q '10.0.0.5, via'; then
      echo "  ${X}→ đường đã quay về router_tru_so sau $t giây${R}"; echo; return 0; fi
    sleep 1
  done
  echo " ${D}quá 60 giây vẫn chưa thấy!${R}"; return 1
}

dung() { # dung <việc sắp làm> : ở chế độ -b thì chờ người bấm Enter
  [ "$TUNG_BUOC" = 1 ] || return 0
  printf "\n  ${B}${V}👉 Nhấn Enter để %s...${R}" "$1"; read -r _ </dev/tty; echo
}

so_do() { # vẽ sơ đồ: đường đang dùng = xanh đậm, dây đứt = đỏ, đường không dùng = mờ
  local vong=0; [ "$KQ_DUONG_HT" = "router_bien" ] && vong=1
  local g="${X}${B}" m="${M}" d="${D}${B}"
  local c_pc="$g" c_cn="$g" c_ts="$g" c_l02="$g" c_vong="$m" l02="═════ L02 ═════"
  [ "$vong" = 1 ] && { c_l02="$m"; c_vong="$g"; }
  [ "$DAY_DUT" = 1 ] && { c_l02="$d"; l02="═══ ✘ L02 ✘ ═══"; }
  echo
  echo "  ${B}Sơ đồ:${R} ${g}xanh = đường gói tin đang đi${R}   ${d}đỏ ✘ = dây bị rút${R}   ${m}mờ = không dùng${R}"
  echo "  ${c_pc}may_tinh_chi_nhanh ── ${c_cn}router_chi_nhanh${R} ${c_l02}${l02}${R} ${c_ts}router_tru_so ── switch_tru_so ── switch_may_chu ── may_chu_web${R}"
  printf "  %30s${c_vong}║${R}%30s${c_vong}║${R}\n" "" ""
  printf "  %29s${c_vong}L03${R}%28s${c_vong}L01${R}\n" "" ""
  printf "  %30s${c_vong}║${R}%30s${c_vong}║${R}\n" "" ""
  printf "  %30s${c_vong}╚════════ router_bien ═════════╝${R}\n" ""
}

# Lỡ Ctrl+C giữa chừng thì vẫn cắm lại dây
trap 'vty "conf t" "interface $IFACE" "no shutdown" "end" 2>/dev/null || true' EXIT

echo
echo "${B}DEMO: RÚT DÂY GIỮA CHI NHÁNH VÀ TRỤ SỞ – MẠNG CÓ TỰ TÌM ĐƯỜNG KHÁC KHÔNG?${R}"
echo "${M}Chi nhánh có 2 đường về trụ sở: đường ngắn (dây trực tiếp) và đường vòng (qua router_bien).${R}"

dung "xem tình trạng BÌNH THƯỜNG"
khung "BƯỚC 1 – BÌNH THƯỜNG: dây còn nguyên" "Mong đợi: đi đường ngắn, thẳng tới router_tru_so"
xem 1

khung "BƯỚC 2 – RÚT DÂY: tắt cổng $IFACE trên $ROUTER" "Mong đợi: OSPF tự chuyển sang đường vòng qua router_bien"
dung "RÚT DÂY (tắt cổng $IFACE trên $ROUTER)"
vty "conf t" "interface $IFACE" "shutdown" "end"; DAY_DUT=1
cho "OSPF đang tính lại đường" "ssh $ROUTER 'show ip route 192.168.20.0/24' | grep -q '10.0.0.10, via'"
xem 2

khung "BƯỚC 3 – CẮM LẠI DÂY: bật lại cổng $IFACE" "Mong đợi: OSPF kết nối lại và quay về đường ngắn"
dung "CẮM LẠI DÂY (bật cổng $IFACE)"
vty "conf t" "interface $IFACE" "no shutdown" "end"; DAY_DUT=0
theo_doi
xem 3
trap - EXIT

dung "xem BẢNG TÓM TẮT"
khung "TÓM TẮT"
echo "${B}$(hang "" "Lối ra" "Metric" "Số chặng" "Hàng xóm" "Web")${R}"
hang "1. Bình thường" "${KQ_DUONG[1]}" "${KQ_METRIC[1]}" "${KQ_CHANG[1]}" "${KQ_HX[1]}" "${KQ_WEB[1]}"
hang "2. Rút dây"     "${KQ_DUONG[2]}" "${KQ_METRIC[2]}" "${KQ_CHANG[2]}" "${KQ_HX[2]}" "${KQ_WEB[2]}"
hang "3. Cắm lại"     "${KQ_DUONG[3]}" "${KQ_METRIC[3]}" "${KQ_CHANG[3]}" "${KQ_HX[3]}" "${KQ_WEB[3]}"
echo
echo "  ${X}${B}KẾT LUẬN:${R} dây đứt → OSPF tự đi đường vòng, web vẫn vào được; cắm lại → tự quay về đường ngắn."
echo "  ${M}Không ai sửa bảng định tuyến bằng tay. Lab đã trở về như ban đầu.${R}"
echo
