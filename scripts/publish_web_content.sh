#!/usr/bin/env bash
# publish_web_content.sh – đưa trang web mới (docker/web) vào may_chu_web đang chạy, không cần dựng lại lab.
# Chạy trong VM:  cd /vagrant && ./scripts/publish_web_content.sh
set -euo pipefail
cd "$(dirname "$0")/.."
docker cp docker/web/default.conf may_chu_web:/etc/nginx/conf.d/default.conf
docker cp docker/web/index.html   may_chu_web:/usr/share/nginx/html/index.html
docker exec may_chu_web nginx -t -q && docker exec may_chu_web nginx -s reload
echo "Da cap nhat trang web. Mo tren Windows: http://192.168.56.10:8080"
# Dựng lại image để lần deploy sau cũng có trang mới
docker build -q -t viqora/web:1.0 docker/web >/dev/null && echo "Da dung lai image viqora/web:1.0"
