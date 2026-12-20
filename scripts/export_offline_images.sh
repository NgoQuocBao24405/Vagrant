#!/usr/bin/env bash
# export_offline_images.sh – đóng gói mọi image của lab thành 1 tệp để dựng lab khi KHÔNG có Internet (NFR05).
# Tạo offline/viqora-images.tar và offline/SHA256SUMS (thư mục offline/ nằm ngoài Git vì quá lớn).
#   cd /vagrant && ./scripts/export_offline_images.sh
# Nạp lại trên máy khác:  docker load -i offline/viqora-images.tar  (kiểm tra: sha256sum -c offline/SHA256SUMS)
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGES=(quay.io/frrouting/frr:containerlab-10.7.1 nicolaka/netshoot:v0.16 viqora/web:1.0 viqora/dns:1.0)
mkdir -p offline
docker save -o offline/viqora-images.tar "${IMAGES[@]}"
( cd offline && sha256sum viqora-images.tar > SHA256SUMS )
ls -lh offline/viqora-images.tar; cat offline/SHA256SUMS
