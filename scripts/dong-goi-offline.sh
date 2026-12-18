#!/usr/bin/env bash
# dong-goi-offline.sh – đóng gói mọi image của lab thành 1 tệp để dựng lab khi KHÔNG có Internet (NFR05).
# Tạo offline/congty-images.tar và offline/SHA256SUMS (thư mục offline/ nằm ngoài Git vì quá lớn).
#   cd /vagrant && ./scripts/dong-goi-offline.sh
# Nạp lại trên máy khác:  docker load -i offline/congty-images.tar  (kiểm tra: sha256sum -c offline/SHA256SUMS)
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGES=(quay.io/frrouting/frr:containerlab-10.7.1 nicolaka/netshoot:v0.16 congty/web:1.0 congty/dns:1.0)
mkdir -p offline
docker save -o offline/congty-images.tar "${IMAGES[@]}"
( cd offline && sha256sum congty-images.tar > SHA256SUMS )
ls -lh offline/congty-images.tar; cat offline/SHA256SUMS
