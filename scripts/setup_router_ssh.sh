#!/usr/bin/env bash
# setup_router_ssh.sh – cho phép gõ "ssh router_tru_so" (không cần admin@, không cần mật khẩu).
# Chạy bằng user vagrant trong máy ảo. Idempotent: chạy lại bao nhiêu lần cũng được.
#   1) tạo khóa ~/.ssh/id_ed25519 nếu chưa có. Khi triển khai, containerlab tự chép mọi
#      ~/.ssh/*.pub vào /home/admin/.ssh/authorized_keys của router FRR -> đăng nhập bằng khóa.
#   2) ghi khối cấu hình cho MỌI router vào ~/.ssh/config: tên router -> địa chỉ quản lý (HostName),
#      vì tên có dấu "_" không được containerlab thêm vào /etc/hosts.
# Danh sách router và địa chỉ quản lý đọc từ network/viqora.yml, thêm router không phải sửa file này.
# Mật khẩu "admin" vẫn dùng được nếu khóa chưa được nạp (lab dựng trước khi có khóa).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
D="$HOME/.ssh"; CFG="$D/config"
BEGIN="# >>> lab viqora (scripts/setup_router_ssh.sh) >>>"; END="# <<< lab viqora <<<"

install -d -m 700 "$D"
[ -f "$D/id_ed25519" ] || ssh-keygen -q -t ed25519 -N "" -C "vagrant@may-ao-lab" -f "$D/id_ed25519"

# "router_tru_so 172.20.20.11" mỗi dòng một router
DS=$(python3 -c '
import sys, yaml
m = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
for r, d in m["routers"].items(): print(r, d["mgmt"])' "$REPO/network/viqora.yml")

touch "$CFG"; chmod 600 "$CFG"
# Bỏ khối cũ (nếu có) rồi ghi lại khối mới ở đầu file (ssh lấy giá trị khớp đầu tiên)
old=$(awk -v b="$BEGIN" -v e="$END" '$0==b{s=1;next} $0==e{s=0;next} !s' "$CFG")
{
  echo "$BEGIN"
  while read -r ten ip; do
    echo "Host $ten"
    echo "    HostName $ip"
    echo "    User admin"
    echo "    IdentityFile ~/.ssh/id_ed25519"
    echo "    StrictHostKeyChecking no"
    echo "    UserKnownHostsFile /dev/null"
    echo "    LogLevel ERROR"
  done <<<"$DS"
  echo "$END"
  if [ -n "$old" ]; then printf '%s\n' "$old"; fi
} > "$CFG.new"
mv "$CFG.new" "$CFG"
echo "Da cau hinh SSH: ssh <ten router>, vd: ssh router_tru_so ($(awk '{print $1}' <<<"$DS" | tr '\n' ' '))"
