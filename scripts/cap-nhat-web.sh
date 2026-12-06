#!/usr/bin/env bash
# cap-nhat-web.sh – đưa trang web mới (docker/web) vào may-chu-web đang chạy, không cần dựng lại lab.
# Chạy trong VM:  cd /vagrant && ./scripts/cap-nhat-web.sh
set -euo pipefail
cd "$(dirname "$0")/.."
docker cp docker/web/default.conf may-chu-web:/etc/nginx/conf.d/default.conf
docker cp docker/web/index.html   may-chu-web:/usr/share/nginx/html/index.html
docker exec may-chu-web nginx -t -q && docker exec may-chu-web nginx -s reload
echo "Da cap nhat trang web. Mo tren Windows: http://192.168.56.10:8080"
# Dựng lại image để lần deploy sau cũng có trang mới
docker build -q -t congty/web:1.0 docker/web >/dev/null && echo "Da dung lai image congty/web:1.0"
