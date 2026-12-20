#!/usr/bin/env bash
# test_config_generation.sh – cấu hình được quản lý như mã nguồn.
#   TC28  bộ sinh cấu hình (scripts/generate_configs.py): dữ liệu hợp lệ, phát hiện dữ liệu sai,
#         nội dung sinh ra đúng thiết kế, file trong repo không lệch dữ liệu (chạy unittest, không cần lab)
#   TC33  cấu hình ĐANG CHẠY trên mọi router trùng khớp cấu hình sinh ra; ai sửa tay trên router sẽ bị phát hiện
#         (cần lab đang chạy; bỏ qua TC33 bằng: BO_QUA_TC33=1)
# Chạy trong VM:  cd /vagrant && ./tests/test_config_generation.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"

# ---------- TC28 ----------
bat_dau_tc TC28 "Bo sinh cau hinh tu network/viqora.yml: kiem tra du lieu, noi dung sinh ra, khong lech repo" sinh_cau_hinh
chay python3 -m unittest -v tests/test_generate_configs.py; rc=$?
chay python3 scripts/generate_configs.py --check; rc2=$?
[ "$rc" = 0 ] && [ "$rc2" = 0 ]; ket_qua TC28 $? "unittest bo sinh cau hinh + --check khong lech"

# ---------- TC33 ----------
if [ "${BO_QUA_TC33:-0}" != 1 ]; then
  bat_dau_tc TC33 "Cau hinh dang chay tren router khop cau hinh sinh ra; sua tay bi phat hien" khop_cau_hinh_chay
  ok=0
  chay ./scripts/backup_router_configs.sh
  kq=$(./scripts/backup_router_configs.sh); grep -q '^LECH' <<<"$kq" && { ghi "co router lech ngay sau khi dung lab"; ok=1; }
  ghi ""; ghi "Gia lap quan tri vien sua tay: doi ip ospf cost eth1 cua router_chi_nhanh 10 -> 50"
  docker exec router_chi_nhanh vtysh -c "conf t" -c "interface eth1" -c "ip ospf cost 50" -c "end" >/dev/null
  chay ./scripts/backup_router_configs.sh
  kq=$(./scripts/backup_router_configs.sh); grep -q '^LECH  router_chi_nhanh' <<<"$kq" || { ghi "KHONG phat hien duoc sua tay"; ok=1; }
  docker exec router_chi_nhanh vtysh -c "conf t" -c "interface eth1" -c "ip ospf cost 10" -c "end" >/dev/null
  ghi "Tra lai cost 10"
  kq=$(./scripts/backup_router_configs.sh); grep -q '^LECH' <<<"$kq" && { ghi "van lech sau khi tra lai"; ok=1; }
  ket_qua TC33 $ok "moi router khop cau hinh sinh ra; sua tay cost 50 tren router_chi_nhanh bi phat hien; tra lai thi khop"
fi
in_tong_ket TC28_33_tong_ket.log "cau hinh duoi dang ma"
exit "$so_fail"
