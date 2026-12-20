#!/usr/bin/env bash
# deploy_network.sh – triển khai hạ tầng mạng Viqora (lab "viqora") bằng containerlab. Chạy trong VM: cd /vagrant && ./scripts/deploy_network.sh
# Tham số thêm được chuyển thẳng cho containerlab, vd: ./scripts/deploy_network.sh --reconfigure
set -euo pipefail
cd "$(dirname "$0")/.."

# Thư mục runtime của lab nằm trên ext4 của VM, không nằm trong /vagrant (vboxsf)
export CLAB_LABDIR_BASE="${CLAB_LABDIR_BASE:-$HOME/clab-runtime}"
mkdir -p "$CLAB_LABDIR_BASE"

# 1) Bridge switch_may_chu (switch LAN máy chủ) phải có trước khi deploy
ip link show switch_may_chu >/dev/null 2>&1 || sudo ip link add switch_may_chu type bridge
sudo ip link set switch_may_chu up

# 2) Docker đặt FORWARD policy DROP và bật br_netfilter: gói đi qua switch_may_chu sẽ bị chặn.
#    Cho phép lưu lượng bên trong switch_may_chu qua chain DOCKER-USER (chain dành cho người dùng).
sudo iptables -C DOCKER-USER -i switch_may_chu -o switch_may_chu -j ACCEPT 2>/dev/null \
  || sudo iptables -I DOCKER-USER -i switch_may_chu -o switch_may_chu -j ACCEPT

# 2b) Khóa SSH + ~/.ssh/config: containerlab chép ~/.ssh/*.pub vào router khi deploy
bash scripts/setup_router_ssh.sh >/dev/null

# 2c) Container của lần dựng trước còn sót (vd sau khi máy ảo khởi động lại, router ở trạng thái Exited)
#     làm deploy báo lỗi: gỡ chúng trước (giữ thư mục lab, như destroy_network.sh)
con_sot=$(docker ps -a --format '{{.Names}}')
if grep -qxE 'router_(tru_so|chi_nhanh|chi_nhanh_2|bien|nha_mang|nha_mang_2)' <<<"$con_sot"; then
  echo "Go container lab cu con sot truoc khi dung lai..."
  containerlab destroy -t topology/viqora.clab.yml >/dev/null 2>&1 || true
fi

# 2d) Cấu hình router/DNS/topology phải khớp dữ liệu network/viqora.yml (ai sửa tay sẽ bị chặn ở đây)
python3 scripts/generate_configs.py --check

# 3) Dựng lab và đo thời gian
start=$(date +%s)
containerlab deploy -t topology/viqora.clab.yml "$@"
echo "deploy_s=$(( $(date +%s) - start ))"

# 3b) Edgeshark: để VS Code (extension Containerlab) bắt gói tin trên interface của node.
#     Lỗi ở bước này không làm hỏng lab, chỉ cảnh báo.
docker compose -f docker/edgeshark/compose.yaml up -d --quiet-pull >/dev/null 2>&1 \
  && echo "Edgeshark chay o cong 5001 (bat goi tin tu VS Code)" \
  || echo "CANH BAO: khong chay duoc Edgeshark (docker compose -f docker/edgeshark/compose.yaml up -d)" >&2
echo "Web noi bo tu Windows: http://192.168.56.10:8080"

# 4) Chờ OSPF hội tụ (router_tru_so – ABR 3 vùng – có 3 neighbor Full), tối đa 120 s
echo "Cho OSPF hoi tu..."
for i in $(seq 1 60); do
  n=$(docker exec router_tru_so vtysh -c "show ip ospf neighbor" 2>/dev/null | grep -c "Full" || true)
  if [ "${n:-0}" -ge 3 ]; then echo "OSPF hoi tu sau ~$(( $(date +%s) - start )) s"; exit 0; fi
  sleep 2
done
echo "OSPF CHUA hoi tu sau 120 s – xem: docker exec router_tru_so vtysh -c 'show ip ospf neighbor'" >&2
exit 1
