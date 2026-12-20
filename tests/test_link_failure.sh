#!/usr/bin/env bash
# test_link_failure.sh – mô phỏng sự cố trên dây day_tru_so_chi_nhanh và đo thời gian mất kết nối.
#   TC20  rút dây (admin-down eth1 của router_chi_nhanh): router biết ngay, OSPF đổi đường tức thì
#   TC21  lỗi im lặng (netem --loss 100 hai đầu dây): dây vẫn "up", chỉ phát hiện khi hết dead interval
#         đo hai lần: timer mặc định hello 10 s/dead 40 s và timer tinh chỉnh hello 1 s/dead 4 s
# Mỗi phép đo lặp SO_LAN lần (mặc định 3); số đo ghi vào docs/evidence/so_lieu_do.csv
#   cd /vagrant && ./tests/test_link_failure.sh            (khoảng 7 phút)
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
SO_LAN="${SO_LAN:-3}"; CHU_KY=0.2
PC=may_tinh_chi_nhanh; DICH=192.168.20.10
R1=router_chi_nhanh; IF1=eth1; R2=router_tru_so; IF2=eth2

cho_den 120 lab_hoi_tu || { echo "Lab chua hoi tu, dung lai" >&2; exit 1; }

# do_gian_doan <tệp ping> <tổng giây> <giây bắt đầu sự cố> <giây kết thúc sự cố> <lệnh gây sự cố> <lệnh gỡ sự cố>
do_gian_doan() {
  local f="$1" tong="$2" bd="$3" kt="$4" gay="$5" go="$6"
  docker exec "$PC" ping -i "$CHU_KY" -W 1 -w "$tong" "$DICH" > "$f" 2>&1 &
  local pid=$!
  sleep "$bd"; eval "$gay"; ghi "  [t=${bd}s] gay su co: $gay"
  sleep 2
  ghi "  duong di trong luc su co: $(docker exec "$PC" traceroute -n -w 1 -q 1 "$DICH" 2>/dev/null | awk 'NR>1{print $2}' | tr '\n' ' ')"
  sleep $(( kt - bd - 2 )); eval "$go"; ghi "  [t=${kt}s] go su co: $go"
  wait "$pid"
  tail -2 "$f" | tee -a "$CUR"
}

# ---------- TC20: rút dây ----------
bat_dau_tc TC20 "Rut day day_tru_so_chi_nhanh (ip link set eth1 down tren router_chi_nhanh), ping moi 0,2 s" rut_day
ok=0
for lan in $(seq 1 "$SO_LAN"); do
  ghi ""; ghi "## Lan $lan"
  f="$EV/TC20_ping_lan$lan.txt"
  do_gian_doan "$f" 25 4 14 "docker exec $R1 ip link set $IF1 down" "docker exec $R1 ip link set $IF1 up"
  g=$(khoang_mat_dai_nhat "$f" "$CHU_KY"); ghi "  => gian doan dai nhat lan $lan: ${g} s"
  ghi_so_lieu "TC20,$lan,rut_day,$g,s"
  awk -v g="$g" 'BEGIN{exit !(g!="NA" && g<=2)}' || ok=1
  cho_den 60 lab_hoi_tu; sleep 3
done
ket_qua TC20 $ok "gian doan khi rut day <= 2 s (NFR06) trong ca $SO_LAN lan"

# ---------- TC21: lỗi im lặng ----------
dat_timer() { # dat_timer <hello> <dead> | dat_timer mac_dinh
  local lenh
  if [ "$1" = mac_dinh ]; then lenh=(-c "no ip ospf hello-interval" -c "no ip ospf dead-interval")
  else lenh=(-c "ip ospf hello-interval $1" -c "ip ospf dead-interval $2"); fi
  docker exec $R1 vtysh -c "conf t" -c "interface $IF1" "${lenh[@]}" -c end
  docker exec $R2 vtysh -c "conf t" -c "interface $IF2" "${lenh[@]}" -c end
  cho_den 90 lab_hoi_tu; sleep 3
  docker exec $R1 vtysh -c "show ip ospf interface $IF1" | grep -E 'Timer intervals' | tee -a "$CUR"
}
gay_im_lang="containerlab tools netem set -n $R1 -i $IF1 --loss 100 >/dev/null && containerlab tools netem set -n $R2 -i $IF2 --loss 100 >/dev/null"
go_im_lang="containerlab tools netem set -n $R1 -i $IF1 >/dev/null && containerlab tools netem set -n $R2 -i $IF2 >/dev/null"

bat_dau_tc TC21 "Loi im lang tren day_tru_so_chi_nhanh (netem loss 100% hai dau): timer mac dinh va timer tinh chinh" loi_im_lang
ok=0
for che_do in mac_dinh tinh_chinh; do
  ghi ""; ghi "### Che do timer: $che_do"
  if [ "$che_do" = mac_dinh ]; then dat_timer mac_dinh; tong=75; kt=60; nguong=45
  else dat_timer 1 4; tong=25; kt=15; nguong=5; fi
  for lan in $(seq 1 "$SO_LAN"); do
    ghi ""; ghi "## $che_do – lan $lan"
    f="$EV/TC21_ping_${che_do}_lan$lan.txt"
    do_gian_doan "$f" "$tong" 4 "$kt" "$gay_im_lang" "$go_im_lang"
    g=$(khoang_mat_dai_nhat "$f" "$CHU_KY"); ghi "  => gian doan dai nhat ($che_do) lan $lan: ${g} s"
    ghi_so_lieu "TC21,$lan,$che_do,$g,s"
    awk -v g="$g" -v n="$nguong" 'BEGIN{exit !(g!="NA" && g<=n)}' || ok=1
    cho_den 90 lab_hoi_tu; sleep 3
  done
done
dat_timer mac_dinh   # trả về cấu hình như configs/ (không lưu)
chay docker logs --since 20m $R2 2>&1 | grep -iE 'adj|nbr|neighbor' | tail -20
ket_qua TC21 $ok "timer mac dinh: gian doan ~ dead interval 40 s (<= 45 s); timer 1/4: <= 5 s (NFR06)"

in_tong_ket TC20_21_tong_ket.log "mo phong su co"
exit "$so_fail"
