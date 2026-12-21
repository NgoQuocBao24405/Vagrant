# Nhật ký tuần

Mỗi tuần ghi: đã làm gì, lệnh/kết quả quan trọng (dán output), lỗi gặp và cách xử lý, quyết định đã chọn.

## Tuần 1–3 (12/10 – 01/11/2026)
- Đã cài Vagrant 2.4.9, VirtualBox 7.2.22r175245.
- Box `bento/ubuntu-24.04 (virtualbox, 202510.26.0, amd64)` đã có trong cache.

## Tuần 4 (02/11 – 08/11/2026)
- Máy: Acer Nitro AN515-57, i7-11800H, 16 GB RAM, Windows 11 Pro 25H2 (build 26200).
- `HyperVisorPresent=True`, Memory integrity đang chạy (08/11). Quyết định xử lý: **HypervisorPresent vẫn True, chấp nhận chế độ NEM** (rủi ro đã ghi nhận). Đo được: `vagrant up` lần đầu (có provision) 204 s, `vagrant up` sau snapshot 56 s, `vagrant provision` lần 2 21 s.
- Box đã lưu trữ: `D:\vagrant-boxes\bento-ubuntu-24.04-202510.26.0-virtualbox-amd64.box` (649 771 027 byte), SHA256 = `f77c344626eb150d6426435b30eee267d406272a3646c1ba25b4cd58bd630494`. Evidence: `TC02_host-check_truoc.txt`.
- Lỗi `vagrant up` lần 1 (`TC03_vagrant_up_lan1_loi.log`): provision dừng ngay sau `apt-get update` repo Docker. Nguyên nhân: `apt_ver` trong `provision_lab_host.sh` dùng `awk … exit`, awk thoát sớm làm `apt-cache` nhận SIGPIPE (mã 141), `set -o pipefail` + `set -e` dừng script. Sửa: awk đọc hết input. `vagrant destroy -f` rồi `up` lại thì thành công (`TC03_vagrant_up.log`).
- Lần đầu kéo `nicolaka/netshoot:v0.16` lỗi tạm thời (mạng); `docker pull` lại thì được, `provision` lần 2 thấy image đã có.
- TC04: `vagrant provision` lần 2 in "da co", không cài gì thêm (`TC04_provision_lan2.log`).
- TC07: Docker 29.9.2 / Compose v5.6.1 / containerlab 0.82.0, giữ phiên bản bằng `apt-mark hold`; storage overlayfs, cgroup v2 + systemd (`TC07_docker_ok.log`).
- Snapshot `base-docker` đã lưu (`W4_snapshot.log`).

## Tuần 5 (09/11 – 15/11/2026)
- TC08: Compose web + dns healthy sau ~12 s; `curl -I 127.0.0.1:8080` → 200; `dig … web.viqora.lab` → 192.168.20.10; BIND 9.20.30. Từ Windows `http://192.168.56.10:8080` không kết nối được (đúng thiết kế) (`TC08_compose.log`).
- TC09: veth ↔ bridge `br-<id>`, `eth0@if15` trong namespace dns, DNAT chỉ cho `127.0.0.1`; sau `compose down` còn 0 veth (`TC09_docker_network.log`).
- frr01: chờ 40 s thì OSPF còn ExStart (hội tụ chậm ở chế độ NEM); sau 60 s cả 2 neighbor Full, PC1 → PC3 ping OK (`W5_frr01.log`).
- Lab viqora: `deploy_s=10`, OSPF hội tụ ~18 s, `test_smoke.sh` 13/13 PASS (`W5_lab_deploy.log`, `W5_lab_smoke.log`, `W5_lab_routing.log`).

## Tuần 6 (16/11 – 22/11/2026)
- Chạy `bash tests/test_lab_operations.sh` ngày 16/11 trên máy Shiro (NEM): **6/6 PASS** (`W6_summary.log`). Toàn bộ script 64 s.
- TC10: `Topology is valid name=viqora nodes=10 links=10`. TC11: bản có `extras` bị từ chối ("the extras node field is removed").
- TC12: 9 container running + `switch_may_chu` 3 cổng; `deploy_s=10`, cả `deploy_network.sh` (kèm chờ OSPF) 18 s.
- TC13: router_tru_so, router_chi_nhanh, router_bien mỗi router 2 neighbor `Full/-`; router_chi_nhanh có `N IA 192.168.10.0/24`, `N IA 192.168.20.0/24`, `N E2 0.0.0.0/0`; 10.255.0.1 = ABR, 10.255.0.3 = ABR/ASBR. Khóa JSON xác nhận trên 10.7.1: `neighbors` → mảng, `nbrState` = "Full/-", `converged` = "Full".
- Lỗi gặp: lần chạy 1 TC13 FAIL vì kiểm tra ~1 s sau khi neighbor Full, SPF chưa tính tuyến. Sửa script: chờ tối đa 90 s tới khi có 2 tuyến IA (thực tế 4 s). Lab không sai.
- TC18: cổng SSH 22 của router_tru_so mở; `containerlab exec`, `docker exec … show version` (FRRouting 10.7.1_git) OK; `graph --mermaid` tạo `~/clab-runtime/clab-viqora/graph/so-do-mang-viqora.clab.mermaid`; web graph :50080 trả 200.
- TC19: description eth3 của router_tru_so đổi thành `TEST-TC19` → `backup_router_configs.sh` → `destroy_network.sh` → `deploy_network.sh` → vẫn còn. Ghi nhận: `backup_router_configs.sh` xuất định dạng chuẩn FRR 10.7.1 (thêm `exit`, đổi thứ tự lệnh) nên lần lưu đầu diff cả 4 tệp; nghĩa không đổi.
- Commit `f02df17` trên `bao`, đã push. Snapshot `w6-ospf` (27 s).
- Quyết định: giữ `enforce-startup-config: true` (configs/ là nguồn sự thật; sửa bằng vtysh phải `backup_router_configs.sh` ngay).
- 16/11: đổi tên abc → viqora, abc.lab → viqora.lab cho dễ hiểu (topology `topology/viqora.clab.yml`, `tests/test_smoke.sh`, `tests/test_lab_operations.sh`, image `viqora/web:1.0`, `viqora/dns:1.0`).
- 17/11: đổi tên thiết bị sang tiếng Việt rõ nghĩa. Router: `router_tru_so`, `router_chi_nhanh`, `router_bien`, `router_nha_mang`; máy: `may_tinh_tru_so`, `may_tinh_chi_nhanh`, `may_chu_web`, `may_chu_dns`, `may_ngoai_internet`; bridge `switch_may_chu` (cổng `sw_tru_so/sw_web/sw_dns`); dây `day-...` thay L01–L10. Topology đặt `prefix: ""` nên tên container = tên node (bỏ tiền tố `clab-viqora-`). Script: `deploy_network.sh`, `destroy_network.sh`, `backup_router_configs.sh`, `provision_lab_host.sh`, `check_windows_prerequisites.ps1`, `archive_vagrant_box.ps1`; tài liệu `ip_address_plan.md`, `weekly_log.md`. VM `clab-host` → `may-ao-lab` (`vagrant reload --provision`, không destroy; hết trùng tên với VM của D:\DoAnChuyenNganh). Thêm `scripts/setup_router_ssh.sh`: `ssh router_tru_so` vào thẳng vtysh bằng khóa, không cần `admin@` hay mật khẩu. Bảng đổi tên ở cuối `docs/ip_address_plan.md`.
  - Kiểm thử sau đổi tên: `test_smoke.sh` lần 1 11/13 (default route O E2 và ping chi nhánh → trụ sở FAIL vì chạy ngay khi SPF chưa xong), chạy lại 13/13 PASS. `test_lab_operations.sh` 6/6 PASS (TC18 thêm bước `ssh router_tru_so`); log lưu ở `docs/evidence/W6_doi-ten_*.log`, giữ nguyên log ngày 16/11.

## Tuần 8–10 (đến 18/12/2026)
- 18/12, máy Shiro (NEM), commit gốc `689b6c1`. Thêm bộ kiểm thử tự động: `tests/lib/test_helpers.sh` (hàm dùng chung), `test_network_functions.sh` (TC13–17), `test_link_failure.sh` (TC20–21), `test_link_degradation.sh` (TC22), `test_packet_capture.sh` (TC23), `test_reproducibility.sh` (TC25–26), `test_offline_deploy.sh` + `scripts/export_offline_images.sh` (TC26 offline), `test_evidence_coverage.sh` (TC27), `test_vagrant_lifecycle.ps1` (TC05, TC06, NFR01) và workflow CI `.github/workflows/lab_ci.yml` (TC24). Số đo gom vào `docs/evidence/so-lieu-do.csv`.
- TC05 PASS: snapshot `tc05-truoc` → tạo tệp thử → restore → tệp thử mất; restore tên không tồn tại báo lỗi (exit 1). TC06 PASS: thêm box từ catalog `file://` 13 s; checksum sai bị từ chối.
- TC13–17 lần 1: TC13, TC14, TC17 PASS; **TC15 FAIL** – bỏ route-map thì phiên hiện `(Policy)` đúng kỳ vọng, nhưng sau khi trả route-map và `clear bgp`, phiên eBGP mất ~4 phút mới Established lại (script chờ 90 s). **TC16 FAIL** 16/20 chiều ping vì chạy ngay lúc BGP vừa lên lại. Lần 2 (cùng ngày, `docs/evidence/TC13-17_lan2/`) 5/5 PASS, TC16 20/20.
- TC20 PASS: rút dây (admin-down eth1 router_chi_nhanh) gián đoạn 0,0 s cả 3 lần; đường đi lúc sự cố 192.168.30.1 → 10.0.0.10 → 10.0.0.1 → 192.168.20.10 (vòng qua router_bien).
- TC21 PASS: lỗi im lặng (netem loss 100%) – timer mặc định 10/40 s gián đoạn 30,0 / 30,4 / 30,4 s; timer 1/4 s gián đoạn 3,2 / 3,6 / 3,0 s.
- TC22 PASS: netem trên dây biên–nhà mạng: RTT 0,083 → 52,462 ms, mất gói 9% (nền 3%), giới hạn 1000 kbit/s cho 0,94 Mbit/s (nền 10387 Mbit/s); gỡ netem RTT về 0,077 ms.
- TC23: lần 1 FAIL do lỗi script (xem dưới); chạy lại PASS – 3 tệp pcap có OSPF Hello, phiên BGP TCP 179, truy vấn DNS `web.viqora.lab` và HTTP GET.
- TC25 **FAIL** 2/3 chu kỳ: thời gian dựng lab đến hội tụ 20,4 / 20,0 / 19,9 s (NFR02 ≤ 180 s đạt), nhưng chu kỳ 1 TC16 chỉ 17/20 chiều ping (web → Internet, dns → chi nhánh, dns → Internet); chu kỳ 2, 3 100%.
- TC26 tài nguyên PASS: RAM các container lab 133 MiB (≤ 3072 MiB), máy ảo dùng 695/5923 MiB, 4 vCPU. TC26 offline: lần 1 FAIL do lỗi script; chạy lại PASS – mất Internet, xóa image, `docker load` gói offline (350 MB, SHA256 khớp), dựng lab (deploy_s=144 khi không có Internet), `test_smoke.sh` 13/13.
- TC24 PASS (CI, `docs/evidence/TC24_ci.log`): run https://github.com/NgoQuocBao24405/Vagrant/actions/runs/50312860552 trên `bao` (commit `1c2e363`) xanh; job `lab_ci` 2 phút 2 giây, TC13–17 5/5 PASS (deploy_s=2, OSPF ~14 s); job `detect_misconfiguration` 5 phút 38 giây, IP sai 10.0.0.66 bị phát hiện (TC13, TC16 FAIL → job xanh).
- TC27 **FAIL** 25/26: mọi TC có bằng chứng trừ TC01 (chưa có tệp TC01_* trong `docs/evidence/`). Lần chạy trước khi có CI: 24/26 (thiếu TC01, TC24).
- Sửa script (lỗi lập trình, không đổi ngưỡng):
  - `scripts/deploy_network.sh`: sau khi máy ảo khởi động lại, container router cũ ở trạng thái Exited làm `containerlab deploy` lỗi; thêm bước gỡ container lab cũ còn sót trước khi deploy.
  - `tests/test_packet_capture.sh`: `tcpdump … | grep -q` + `pipefail` – grep thoát sớm, tcpdump nhận SIGPIPE nên kiểm tra báo lỗi giả; đổi sang `grep … >/dev/null`.
  - `tests/test_offline_deploy.sh`: `SHA256SUMS` ghi tên tệp tương đối nên `sha256sum -c` phải chạy trong `offline/`.
  - Log lần 1 của TC23 và TC26 offline giữ lại với hậu tố `_lan1-loi-script`.
- Sau khi chạy xong, `deploy_network.sh` OSPF hội tụ ~17 s; `test_smoke.sh` ngay sau đó 11/13 (SPF chưa xong), chạy lại 13/13 PASS.
- 18/12 tối: gom toàn bộ đồ án vào `D:\DACN_2380600151_NgoQuocBao\` (01_BaoCao, 02_MaNguon_Vagrant, 03_HuongDan, 04_KeHoach, 05_BieuMau, 06_Video, 07_BoxVagrant, 99_LuuTru). Repo chép sang `02_MaNguon_Vagrant` (giữ `.git`, `.vagrant`), box sang `07_BoxVagrant` (sửa `url` trong `boxes/metadata.json`, `$Dest` của `archive_vagrant_box.ps1`, đường dẫn trong `check_windows_prerequisites.ps1`).
  - NFR01: `vagrant up` máy ảo đã tạo (từ poweroff) ở thư mục mới **49,5 s** (≤ 120 s, PASS) – `docs/evidence/NFR01_vagrant-up-lan-sau.log`. Sau đó `deploy_network.sh` OSPF hội tụ ~16 s, `test_smoke.sh` 13/13 PASS.
  - Lỗi gặp: sau khi chép thư mục, `private_key` trong `.vagrant` nhận quyền kế thừa (Everyone) nên OpenSSH bỏ khóa, `vagrant ssh` treo chờ mật khẩu. Sửa: `icacls <private_key> /inheritance:r /grant:r "<user>:F"`.

## 20/12/2026 – Mở rộng hạ tầng Viqora

- Đổi tên công ty giả định thành **Công ty Cổ phần Viqora** (`viqora.lab`, lab `viqora`); script đặt tên tiếng Anh theo nghiệp vụ, nối bằng `_`; thiết bị dùng `_`.
- Cấu hình được sinh từ một file dữ liệu `network/viqora.yml` (Jinja2): FRR, zone DNS, topology, cấu hình Cisco IOS cho Packet Tracer, bảng IP.
- Mở rộng lên 15 thiết bị: VLAN 10/11/12 ở trụ sở (switch_tru_so, định tuyến liên VLAN trên router_tru_so), chi nhánh 2 ở OSPF area 2 stub, nhà mạng 2 (AS65002) với chính sách chính/dự phòng (local-preference 200, AS-path prepend).
- Kiểm thử viết trước (TC28–TC33), chạy thử trên máy Shiro: TC13–TC17, TC28–TC33 PASS; kiểm tra nhanh 15/15.

## 22/12/2026 – Đồng bộ lab với mô hình Packet Tracer

- Lab và Packet Tracer dùng chung một thiết kế sinh từ `network/viqora.yml`: LAN máy chủ là VLAN 20 qua trunk, 16 thiết bị, hai nhà mạng dùng tuyến tĩnh AD 1 và floating static AD 250 (thay local-preference/prepend).
- Thêm 10 unittest chống lệch FRR ↔ IOS (tổng 33).
- Đo lại: TC10–TC19, TC23, TC28–TC31, TC33 PASS; TC32 FAIL 3 lần khi máy ảo bị đứng hình, PASS ở lần không bị. Chi tiết: `docs/evidence/dong_bo_lab_pt_20261222/GHI_CHU.md`.
