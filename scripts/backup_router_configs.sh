#!/usr/bin/env bash
# backup_router_configs.sh – chép cấu hình đang chạy của 4 router về configs/<router>/frr.conf
# Dùng sau khi sửa router bằng vtysh, TRƯỚC khi destroy/deploy lại
# (lab dùng enforce-startup-config: configs/ là nguồn sự thật).
set -euo pipefail
cd "$(dirname "$0")/.."
for r in router_tru_so router_chi_nhanh router_bien router_nha_mang; do
  docker exec "$r" vtysh -c "write memory" >/dev/null
  docker exec "$r" vtysh -c "show running-config" \
    | sed '1,/^Current configuration:/d' | sed '/^end$/d' > "configs/$r/frr.conf.new"
  mv "configs/$r/frr.conf.new" "configs/$r/frr.conf"
  echo "Da luu configs/$r/frr.conf"
done
echo; git status --short configs/ 2>/dev/null || true
echo "Nho commit thay doi (tren Windows: GitHub Desktop hoac VS Code)."
