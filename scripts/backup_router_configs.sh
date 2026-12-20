#!/usr/bin/env bash
# backup_router_configs.sh – sao lưu cấu hình ĐANG CHẠY của mọi router về backups/<router>/frr.conf
# và so với cấu hình chuẩn sinh từ dữ liệu (configs/<router>/frr.conf) để thấy ai đã sửa gì trên router.
# Cấu hình chuẩn KHÔNG bị ghi đè: muốn thay đổi lâu dài thì sửa network/viqora.yml rồi chạy
#   python3 scripts/generate_configs.py && ./scripts/destroy_network.sh && ./scripts/deploy_network.sh
# Chạy trong VM khi lab đang chạy:  cd /vagrant && ./scripts/backup_router_configs.sh
set -euo pipefail
cd "$(dirname "$0")/.."
lech=0
for r in $(ls -d configs/router_* | xargs -n1 basename); do
  mkdir -p "backups/$r"
  docker exec "$r" vtysh -c "show running-config" \
    | sed '1,/^Current configuration:/d' | sed '/^end$/d' > "backups/$r/frr.conf"
  if diff -q "configs/$r/frr.conf" "backups/$r/frr.conf" >/dev/null; then
    echo "KHOP  $r: cau hinh dang chay = cau hinh chuan"
  else
    echo "LECH  $r: cau hinh dang chay khac cau hinh chuan:"; lech=$((lech+1))
    diff -u "configs/$r/frr.conf" "backups/$r/frr.conf" | sed -n '3,$p' | sed 's/^/        /' || true
  fi
done
echo "Da sao luu vao backups/ ($lech router lech)."
exit 0
