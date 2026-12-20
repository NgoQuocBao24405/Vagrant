#!/usr/bin/env bash
# test_offline_deploy.sh – TC26 (phần offline, NFR05): cắt đường ra Internet của máy ảo, xóa image,
# nạp lại từ offline/viqora-images.tar rồi dựng lab và kiểm tra. Đường ra Internet luôn được trả lại khi kết thúc.
#   cd /vagrant && ./scripts/export_offline_images.sh && ./tests/test_offline_deploy.sh
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
TAR=offline/viqora-images.tar
[ -f "$TAR" ] || { echo "Chua co $TAR – chay ./scripts/export_offline_images.sh truoc" >&2; exit 1; }
GW=$(ip route show default | awk '{print $3; exit}'); DEV=$(ip route show default | awk '{print $5; exit}')
tra_lai_mang() { ip route show default | grep -q . || sudo ip route add default via "$GW" dev "$DEV"; }
trap tra_lai_mang EXIT

bat_dau_tc TC26 "Dung lab khi khong co Internet tu goi image offline" offline
ok=0
# SHA256SUMS ghi ten tep tuong doi (tao trong offline/) nen phai kiem tra tu ben trong offline/
chay bash -c "cd offline && sha256sum -c SHA256SUMS" && ghi "SHA256 khop" || ok=1
./scripts/destroy_network.sh >/dev/null 2>&1
chay sudo ip route del default
chay bash -c "curl -sS -m 5 -o /dev/null https://quay.io && echo 'VAN CO INTERNET' || echo 'Da mat Internet (dung ky vong)'"
chay docker rmi -f quay.io/frrouting/frr:containerlab-10.7.1 nicolaka/netshoot:v0.16 viqora/web:1.0 viqora/dns:1.0
chay docker load -i "$TAR" || ok=1
chay ./scripts/deploy_network.sh || ok=1
cho_den 120 lab_hoi_tu || ok=1
chay ./tests/test_smoke.sh || ok=1
tra_lai_mang
chay bash -c "curl -sS -m 10 -o /dev/null -w 'Internet tro lai: HTTP %{http_code}\n' https://quay.io/ || true"
ket_qua TC26 $ok "mat Internet, nap image tu tep tar, dung lab va kiem tra nhanh deu dat (NFR05)"
in_tong_ket TC26_offline_tong_ket.log "offline"
exit "$so_fail"
