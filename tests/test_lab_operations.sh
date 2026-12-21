#!/usr/bin/env bash
# test_lab_operations.sh – kiểm thử vận hành lab (TC10, TC11, TC12, TC13, TC18, TC19) và lưu bằng chứng:
#   kiểm tra cú pháp topology, triển khai, hội tụ OSPF, truy cập thiết bị, thay đổi cấu hình qua mã.
# Chạy trong VM:  cd /vagrant && bash tests/test_lab_operations.sh
# Mỗi TC in PASS/FAIL; log đầy đủ ở docs/evidence/W6_<TC>.log. Exit code = số TC FAIL.
set -uo pipefail
cd "$(dirname "$0")/.."
export CLAB_LABDIR_BASE="${CLAB_LABDIR_BASE:-$HOME/clab-runtime}"
EV="${EV:-docs/evidence}"; mkdir -p "$EV"
TOPO=topology/viqora.clab.yml
fail=0; summary=()
log() { echo "$*" | tee -a "$CUR"; }
run() { log ""; log "\$ $*"; "$@" 2>&1 | tee -a "$CUR"; return "${PIPESTATUS[0]}"; }
start_tc() { CUR="$EV/W6_$1.log"; : > "$CUR"; log "# $1 – $2 ($(date -Iseconds))"; }
result() { if [ "$2" = 0 ]; then summary+=("PASS  $1  $3"); else summary+=("FAIL  $1  $3"); fail=$((fail+1)); fi; log "=> $1: $([ "$2" = 0 ] && echo PASS || echo FAIL)"; }

# ---------- TC10: topology hợp lệ ----------
start_tc TC10 "containerlab validate topology viqora"
run containerlab validate -t "$TOPO"; rc=$?
result TC10 $rc "validate viqora.clab.yml không lỗi"

# ---------- TC11: khóa 'extras' (đã bỏ từ 0.81) phải bị từ chối ----------
start_tc TC11 "topology cố ý chứa khóa extras phải bị từ chối"
LEG=/tmp/viqora-legacy.clab.yml
sed '/^    router_tru_so:$/a\      extras: {}' "$TOPO" > "$LEG"
run grep -n -A2 '^    router_tru_so:' "$LEG"
run containerlab validate -t "$LEG"; rc=$?
[ "$rc" -ne 0 ] && r=0 || r=1
result TC11 $r "bản có extras bị báo lỗi (exit=$rc)"

# ---------- TC12: deploy đủ 16 container, switch_may_chu 3 cổng ----------
start_tc TC12 "deploy lab viqora: 16 container (6 router, 2 switch, 8 máy), switch_may_chu 3 cổng"
containerlab destroy -t "$TOPO" >/dev/null 2>&1 || true
t0=$(date +%s); run ./scripts/deploy_network.sh; drc=$?; T_DEPLOY_END=$(date +%s)
log "thoi_gian_deploy=$((T_DEPLOY_END-t0))s"
run containerlab inspect -t "$TOPO"
n=$(docker ps --filter label=containerlab=viqora --format '{{.Names}}' | wc -l)
p=$(docker exec switch_may_chu bridge link | grep -c "master br0")
run docker exec switch_may_chu bridge vlan show
log "so_container=$n  so_cong_switch_may_chu=$p  deploy_exit=$drc"
[ "$drc" = 0 ] && [ "$n" = 16 ] && [ "$p" = 3 ]; result TC12 $? "$n container, switch_may_chu $p cổng"

# ---------- TC13: OSPF hai vùng hội tụ ----------
start_tc TC13 "OSPF: mỗi router 2 neighbor Full, router_chi_nhanh có route liên vùng tới LAN HQ"
ok=0
# Chờ SPF chạy xong (tối đa 90s) trước khi kiểm tra: ngay sau deploy neighbor vừa Full nhưng chưa có route IA.
for i in $(seq 1 90); do
  docker exec router_chi_nhanh vtysh -c "show ip ospf route" | grep -E '192\.168\.(10|20)\.0/24' | grep -c 'IA' | grep -qx 2 && break
  sleep 1
done
log "thoi_gian_hoi_tu_sau_deploy=$(( $(date +%s)-T_DEPLOY_END ))s (cho toi da 90s)"
for r in router_tru_so router_chi_nhanh router_bien; do
  run docker exec $r vtysh -c "show ip ospf neighbor"
  c=$(docker exec $r vtysh -c "show ip ospf neighbor" | grep -c Full)
  log "$r: $c neighbor Full"; [ "$c" -ge 2 ] || ok=1
done
run docker exec router_chi_nhanh vtysh -c "show ip ospf route"
run docker exec router_chi_nhanh vtysh -c "show ip route ospf"
run docker exec router_tru_so vtysh -c "show ip ospf border-routers"
run docker exec router_chi_nhanh vtysh -c "show ip ospf database summary"
run docker exec router_tru_so vtysh -c "show ip ospf interface eth2"
run docker exec router_chi_nhanh vtysh -c "show ip ospf neighbor json"
docker exec router_chi_nhanh vtysh -c "show ip ospf route" | grep -E '192\.168\.10\.0/24|192\.168\.20\.0/24' | grep -q 'IA' || ok=1
result TC13 $ok "3 router x 2 neighbor Full; router_chi_nhanh thấy 192.168.10/20.0 dạng IA"

# ---------- TC18: truy cập node bằng ssh / exec / graph ----------
start_tc TC18 "truy cập node: cổng SSH, ssh theo tên, containerlab exec, docker exec, graph"
ok=0
run bash -c "timeout 3 bash -c '</dev/tcp/172.20.20.11/22' && echo 'cong SSH 22 cua router_tru_so mo'" || ok=1
run containerlab exec -t "$TOPO" --label clab-node-name=may_tinh_chi_nhanh --cmd "ip -br addr show eth1" || ok=1
run docker exec router_tru_so vtysh -c "show version" || ok=1
run ssh -o BatchMode=yes router_tru_so "show ip ospf neighbor" || ok=1   # ssh theo tên, không mật khẩu
run containerlab graph -t "$TOPO" --mermaid || ok=1
ls clab/*.mermaid "$CLAB_LABDIR_BASE"/clab-viqora/*.mermaid 2>/dev/null | tee -a "$CUR"
( timeout 15 containerlab graph -t "$TOPO" --srv 0.0.0.0:50080 >/dev/null 2>&1 & ); sleep 5
run bash -c "curl -s -o /dev/null -w 'graph web http_code=%{http_code}\n' http://127.0.0.1:50080" || ok=1
log "Mo tren Windows: http://192.168.56.10:50080 trong luc chay: containerlab graph -t $TOPO"
result TC18 $ok "ssh port, ssh router_tru_so, exec, graph đều phản hồi"

# ---------- TC19: thay đổi cấu hình qua mã (sửa dữ liệu -> sinh -> triển khai lại) ----------
start_tc TC19 "sửa mô tả cổng trong network/viqora.yml, sinh cấu hình, triển khai lại: router có mô tả mới"
cp network/viqora.yml /tmp/viqora.yml.bak
run sed -i 's/desc: "day_trunk_tru_so toi switch_tru_so eth1 (trunk VLAN 10,11,12,20)"/desc: "TEST-TC19 trunk VLAN 10,11,12,20"/' network/viqora.yml
run python3 scripts/generate_configs.py
run git --no-pager diff --stat configs/
run git --no-pager diff configs/router_tru_so/frr.conf
run ./scripts/destroy_network.sh
run ./scripts/deploy_network.sh
run bash -c "docker exec router_tru_so vtysh -c 'show running-config' | grep -B1 -A2 TEST-TC19"
kq=$(docker exec router_tru_so vtysh -c "show running-config"); grep -q TEST-TC19 <<<"$kq"; rc=$?
# Hoàn nguyên dữ liệu và cấu hình như cũ
cp /tmp/viqora.yml.bak network/viqora.yml && run python3 scripts/generate_configs.py
run ./scripts/destroy_network.sh
run ./scripts/deploy_network.sh
result TC19 $rc "mô tả TEST-TC19 sửa trong dữ liệu xuất hiện trên router sau khi triển khai lại; đã hoàn nguyên"

# ---------- Tổng kết ----------
CUR="$EV/W6_summary.log"; : > "$CUR"
log "# W6 tổng kết ($(date -Iseconds))"
for s in "${summary[@]}"; do log "$s"; done
log "----"; [ "$fail" = 0 ] && log "TAT CA PASS" || log "$fail TC FAIL"
exit "$fail"
