#!/usr/bin/env bash
# dung-lab.sh – dựng lab "congty" bằng containerlab. Chạy trong VM: cd /vagrant && ./scripts/dung-lab.sh
# Tham số thêm được chuyển thẳng cho containerlab, vd: ./scripts/dung-lab.sh --reconfigure
set -euo pipefail
cd "$(dirname "$0")/.."

# Thư mục runtime của lab nằm trên ext4 của VM, không nằm trong /vagrant (vboxsf)
export CLAB_LABDIR_BASE="${CLAB_LABDIR_BASE:-$HOME/clab-runtime}"
mkdir -p "$CLAB_LABDIR_BASE"

# 1) Bridge switch-may-chu (switch LAN máy chủ) phải có trước khi deploy
ip link show switch-may-chu >/dev/null 2>&1 || sudo ip link add switch-may-chu type bridge
sudo ip link set switch-may-chu up

# 2) Docker đặt FORWARD policy DROP và bật br_netfilter: gói đi qua switch-may-chu sẽ bị chặn.
#    Cho phép lưu lượng bên trong switch-may-chu qua chain DOCKER-USER (chain dành cho người dùng).
sudo iptables -C DOCKER-USER -i switch-may-chu -o switch-may-chu -j ACCEPT 2>/dev/null \
  || sudo iptables -I DOCKER-USER -i switch-may-chu -o switch-may-chu -j ACCEPT

# 2b) Khóa SSH + ~/.ssh/config: containerlab chép ~/.ssh/*.pub vào router khi deploy
bash scripts/cau-hinh-ssh.sh >/dev/null

# 2c) Container của lần dựng trước còn sót (vd sau khi máy ảo khởi động lại, router ở trạng thái Exited)
#     làm deploy báo lỗi: gỡ chúng trước (giữ thư mục lab, như go-lab.sh)
if docker ps -a --format '{{.Names}}' | grep -qxE 'router-(tru-so|chi-nhanh|bien|nha-mang)'; then
  echo "Go container lab cu con sot truoc khi dung lai..."
  containerlab destroy -t clab/so-do-mang-congty.clab.yml >/dev/null 2>&1 || true
fi

# 3) Dựng lab và đo thời gian
start=$(date +%s)
containerlab deploy -t clab/so-do-mang-congty.clab.yml "$@"
echo "deploy_s=$(( $(date +%s) - start ))"

# 3b) Edgeshark: để VS Code (extension Containerlab) bắt gói tin trên interface của node.
#     Lỗi ở bước này không làm hỏng lab, chỉ cảnh báo.
docker compose -f docker/edgeshark/compose.yaml up -d --quiet-pull >/dev/null 2>&1 \
  && echo "Edgeshark chay o cong 5001 (bat goi tin tu VS Code)" \
  || echo "CANH BAO: khong chay duoc Edgeshark (docker compose -f docker/edgeshark/compose.yaml up -d)" >&2
echo "Web noi bo tu Windows: http://192.168.56.10:8080"

# 4) Chờ OSPF hội tụ (router-tru-so có 2 neighbor Full), tối đa 120 s
echo "Cho OSPF hoi tu..."
for i in $(seq 1 60); do
  n=$(docker exec router-tru-so vtysh -c "show ip ospf neighbor" 2>/dev/null | grep -c "Full" || true)
  if [ "${n:-0}" -ge 2 ]; then echo "OSPF hoi tu sau ~$(( $(date +%s) - start )) s"; exit 0; fi
  sleep 2
done
echo "OSPF CHUA hoi tu sau 120 s – xem: docker exec router-tru-so vtysh -c 'show ip ospf neighbor'" >&2
exit 1
