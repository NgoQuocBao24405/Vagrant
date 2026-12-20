#!/usr/bin/env bash
# check_web_service.sh – kiểm tra dịch vụ web nội bộ như người quản trị mạng:
# đứng ở từng máy, hỏi DNS, gọi web, đo mã HTTP + thời gian, và xem máy chủ "thấy" ai đang gọi.
# Chạy trong VM:  cd /vagrant && ./scripts/check_web_service.sh
set -uo pipefail
export LC_ALL=C.UTF-8
B=$'\e[1m'; X=$'\e[32m'; D=$'\e[31m'; V=$'\e[33m'; M=$'\e[2m'; R=$'\e[0m'
pad() { local s="$1" w="$2" n; n=$(( w - ${#s} )); [ "$n" -lt 0 ] && n=0; printf "%s%*s" "$s" "$n" ""; }
TEN=web.viqora.lab

echo
echo "${B}KIỂM TRA DỊCH VỤ WEB NỘI BỘ  http://$TEN${R}"
echo "${M}Đứng ở từng máy trong lab: hỏi DNS → gọi máy chủ web → đo kết quả${R}"
echo
echo "  ${B}$(pad "Máy đứng gọi" 20) $(pad "DNS trả về" 15) $(pad "HTTP" 9) $(pad "Thời gian" 10) Máy chủ thấy bạn là${R}"
echo "  $(printf '─%.0s' $(seq 1 92))"
for may in may_ke_toan may_tinh_chi_nhanh may_tinh_chi_nhanh_2 may_ngoai_internet; do
  ip=$(docker exec "$may" dig +short +time=2 +tries=1 "$TEN" 2>/dev/null | grep -E '^[0-9.]+$' | head -1)
  [ -z "$ip" ] && ip="không thấy tên"
  kq=$(docker exec "$may" curl -s --max-time 4 -w '\n@@%{http_code} %{time_total}' "http://$TEN" 2>/dev/null)
  ma=$(echo "$kq" | sed -n 's/^@@\([0-9]*\) .*/\1/p'); tg=$(echo "$kq" | sed -n 's/^@@[0-9]* \(.*\)/\1/p')
  thay=$(echo "$kq" | grep -o 'class="lon">[^<]*' | head -1 | sed 's/.*">//')
  if [ "$ma" = 200 ]; then trang="${X}$(pad "200 OK" 8)${R}"; tgs="$(awk -v t="$tg" 'BEGIN{printf "%.0f ms", t*1000}')"
  elif [ "$may" = may_ngoai_internet ]; then trang="${V}$(pad "chặn" 8)${R}"; tgs="-"; thay="${V}Người ngoài không thấy web nội bộ (đúng thiết kế)${R}"
  else trang="${D}$(pad "lỗi" 8)${R}"; tgs="-"; thay="${D}không truy cập được – cần kiểm tra${R}"; fi
  printf "  %s %s %s  %s %s\n" "$(pad "$may" 20)" "$(pad "$ip" 15)" "$trang" "$(pad "$tgs" 10)" "${thay:-?}"
done
echo
echo "  ${M}DNS trả về = địa chỉ mà máy chủ DNS (192.168.20.53) trả lời cho tên $TEN${R}"
echo "  ${M}Máy ngoài Internet không dùng DNS nội bộ nên không biết tên $TEN – web nội bộ chỉ dành cho nhân viên${R}"
echo "  ${M}HTTP 200 OK = máy chủ web trả trang thành công · Máy chủ thấy bạn là = do chính Nginx ghi theo IP người gọi${R}"
echo
echo "  ${B}👉 Xem trang web bằng trình duyệt: http://192.168.56.10:8080${R}  ${M}(giữ Ctrl + bấm vào link)${R}"
echo
