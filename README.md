# Giả lập và mô phỏng hạ tầng mạng dưới dạng mã

Đồ án chuyên ngành (HUTECH, Mạng máy tính). Toàn bộ hạ tầng mạng của **Công ty Cổ phần Viqora** được mô tả bằng mã. Viqora là tên công ty giả định, không liên quan doanh nghiệp có thật.

- **Vagrant + VirtualBox** dựng máy ảo Ubuntu 24.04 `may-ao-lab` (lớp hạ tầng).
- **Docker Engine** trong máy ảo chạy mọi thiết bị dưới dạng container (lớp thực thi).
- **ContainerLab** đọc file YAML để nối các container thành mạng (lớp mô hình).
- **FRR** chạy OSPF 3 vùng (area 0, 1, 2 stub) và BGP với 2 nhà mạng; switch trụ sở chia **4 VLAN 802.1Q** (3 phòng ban + máy chủ); **BIND9** và **Nginx** là dịch vụ DNS và Web.
- **Một file dữ liệu duy nhất** `network/viqora.yml` sinh ra mọi cấu hình (router, DNS, topology, cấu hình Cisco cho Packet Tracer, bảng IP).
- **Lab và mô hình Packet Tracer là cùng một mạng**: cùng thiết bị, dây nối, VLAN, IP, OSPF, BGP và tuyến tĩnh; `tests/test_generate_configs.py` báo lỗi nếu hai bên lệch nhau.

```
Windows (Vagrant, VirtualBox, Git)
 └─ máy ảo may-ao-lab 192.168.56.10 (Ubuntu 24.04, Docker, containerlab)
     └─ lab "viqora" – 16 thiết bị
        Trụ sở     : router_tru_so (ABR area 0/1/2, định tuyến liên VLAN) · switch_tru_so (VLAN 10/11/12, trunk VLAN 20)
                     may_ke_toan · may_kinh_doanh · may_ky_thuat · switch_may_chu (VLAN 20) · may_chu_web · may_chu_dns
        Chi nhánh 1: router_chi_nhanh (area 1, 2 đường lên) · may_tinh_chi_nhanh
        Chi nhánh 2: router_chi_nhanh_2 (area 2 stub) · may_tinh_chi_nhanh_2
        Biên       : router_bien (ABR + ASBR, AS65001)
        Nhà mạng   : router_nha_mang (AS65000, đường chính) · router_nha_mang_2 (AS65002, dự phòng) · may_ngoai_internet
```

Bảng địa chỉ IP đầy đủ: [docs/ip_address_plan.md](docs/ip_address_plan.md) (sinh tự động).

## Yêu cầu máy

| Thành phần | Phiên bản |
|---|---|
| Windows 10/11 64-bit, RAM ≥ 8 GB (khuyên 16 GB), ổ trống ≥ 40 GB | |
| VirtualBox | 7.2.x (đã thử 7.2.22) |
| Vagrant | 2.4.9 |
| Git | bất kỳ, đặt `core.autocrlf input` |

Kiểm tra máy: `powershell -ExecutionPolicy Bypass -File .\scripts\check_windows_prerequisites.ps1`

## Chạy nhanh

```powershell
# Windows PowerShell, trong thư mục repo
vagrant up          # lần đầu 10–20 phút: cài Docker, containerlab, build image
vagrant ssh
```
```bash
# Trong máy ảo (tự vào /vagrant)
./scripts/deploy_network.sh && ./tests/test_smoke.sh
```

Máy yếu: `$env:LAB_CPUS=2; $env:LAB_MEM=4096; vagrant up`. Khi tắt máy ảo dùng `vagrant halt` (không để trạng thái saved).

## Thao tác hằng ngày

| Việc | Lệnh (trong máy ảo, thư mục /vagrant) |
|---|---|
| Triển khai mạng | `./scripts/deploy_network.sh` |
| Kiểm tra nhanh (15 mục) | `./tests/test_smoke.sh` |
| Vào router bằng SSH (không cần mật khẩu) | `ssh router_tru_so` |
| Vào router (CLI FRR) | `docker exec -it router_tru_so vtysh` |
| Vào máy tính | `docker exec -it may_ke_toan bash` |
| Đổi cấu hình (cách đúng) | sửa `network/viqora.yml` → `python3 scripts/generate_configs.py` → `./scripts/destroy_network.sh && ./scripts/deploy_network.sh` |
| Xem router có bị sửa tay không | `./scripts/backup_router_configs.sh` (sao lưu vào `backups/`, báo KHOP/LECH) |
| Trình diễn rút dây chi nhánh (OSPF) | `./scripts/simulate_link_failover.sh -b` |
| Trình diễn sự cố nhà mạng (BGP) | `./scripts/simulate_isp_failover.sh -b` |
| Kiểm tra web từ các máy | `./scripts/check_web_service.sh` |
| Gỡ lab | `./scripts/destroy_network.sh` |
| Tắt máy ảo (trên Windows) | `vagrant halt` |

Web nội bộ mở từ trình duyệt Windows: http://192.168.56.10:8080

## Cấu trúc repo

```
network/viqora.yml          NGUỒN DỮ LIỆU DUY NHẤT: thiết bị, cổng, IP, OSPF, BGP, VLAN, DNS
templates/*.j2              mẫu Jinja2 để sinh cấu hình
scripts/generate_configs.py bộ sinh cấu hình (kiểm tra dữ liệu, sinh file, --check phát hiện lệch)
configs/                    cấu hình router FRR + DNS (SINH RA, không sửa tay) và named.conf
topology/viqora.clab.yml    sơ đồ lab cho containerlab (SINH RA)
packet_tracer/viqora.pkt    mô hình Packet Tracer cấu hình thật (xem packet_tracer/README.md)
packet_tracer/configs/      cấu hình Cisco IOS để dán vào Packet Tracer (SINH RA)
docker/                     Dockerfile web/dns, compose chạy thử, Edgeshark
scripts/                    vận hành: deploy_network, destroy_network, provision_lab_host, backup_router_configs, ...
tests/                      kiểm thử TC05–TC34 (bảng dưới); tests/lib/test_helpers.sh là hàm dùng chung
.github/workflows/lab_ci.yml CI: sinh cấu hình, dựng lab, chạy kiểm thử trên GitHub
docs/                       bảng IP, nhật ký tuần, bằng chứng kiểm thử (docs/evidence/)
Vagrantfile                 máy ảo may-ao-lab
```

## Kiểm thử

Bằng chứng ghi vào `docs/evidence/TCxx_*.log`, số đo gom vào `docs/evidence/so_lieu_do.csv`.

| Script | Test case | Nội dung | Thời gian |
|---|---|---|---|
| `tests/test_vagrant_lifecycle.ps1` (Windows) | TC05, TC06, NFR01 | snapshot; box cục bộ, checksum sai bị từ chối; đo `vagrant up` | ~3 phút |
| `tests/test_smoke.sh` | – | 15 phép kiểm tra nhanh OSPF/BGP/VLAN/ping/DNS/HTTP | ~15 s |
| `tests/test_lab_operations.sh` | TC10–TC13, TC18, TC19 | cú pháp topology, triển khai 16 container, truy cập thiết bị, đổi cấu hình qua mã | ~5 phút |
| `tests/test_network_functions.sh` | TC13–TC17 | OSPF nhiều vùng, eBGP, eBGP theo RFC 8212, ma trận ping 8 máy + traceroute, DNS/Web | 1–6 phút |
| `tests/test_link_failure.sh` | TC20, TC21 | rút dây; lỗi im lặng với timer OSPF mặc định và tinh chỉnh | ~9 phút |
| `tests/test_link_degradation.sh` | TC22 | netem: trễ, jitter, mất gói, giới hạn băng thông | ~2 phút |
| `tests/test_packet_capture.sh` | TC23 | bắt gói OSPF, BGP, DNS, HTTP ra `.pcap` | ~1 phút |
| `tests/test_reproducibility.sh` | TC25, TC26 | 3 chu kỳ gỡ → dựng → kiểm thử; RAM/CPU | ~6 phút |
| `scripts/export_offline_images.sh` + `tests/test_offline_deploy.sh` | TC26 | dựng lab khi không có Internet | ~3 phút |
| `tests/test_evidence_coverage.sh` | TC27 | mỗi test case có tệp bằng chứng | vài giây |
| `tests/test_config_generation.sh` | TC28, TC33, TC34 | bộ sinh cấu hình (33 unittest, gồm kiểm tra mô hình Packet Tracer và chống lệch lab ↔ Packet Tracer); cấu hình đang chạy khớp mã, sửa tay bị phát hiện | ~1 phút |
| `tests/test_vlan_segmentation.sh` | TC29 | trunk/access, cách ly lớp 2 giữa VLAN, định tuyến liên VLAN | ~30 s |
| `tests/test_ospf_multi_area.sh` | TC30 | ABR 3 vùng, area 2 stub chỉ nhận default O IA | ~20 s |
| `tests/test_isp_redundancy.sh` | TC31, TC32 | 2 nhà mạng, tuyến tĩnh dự phòng (floating static AD 250); rút dây nhà mạng 1 tự chuyển nhà mạng 2 và quay về | ~2 phút |
| `.github/workflows/lab_ci.yml` | TC24 | CI: TC28 + dựng lab + TC13–17, TC29–32; job thứ hai cố ý cấu hình sai và phải bị phát hiện | vài phút |

Chạy trong máy ảo: `cd /vagrant && ./tests/<tên script>`. Bộ sinh cấu hình chạy được cả trên Windows (cần Python 3 + `pip install pyyaml jinja2`).

## Tên thiết bị và SSH

Tên thiết bị dùng dấu `_` (vd `router_tru_so`); tên container = tên thiết bị (topology đặt `prefix: ""`). Riêng tên máy ảo giữ `may-ao-lab` vì tên máy Linux không cho phép dấu `_`.
Tên có dấu `_` không được containerlab thêm vào `/etc/hosts`, nên `scripts/setup_router_ssh.sh` (gọi từ `provision_lab_host.sh` và `deploy_network.sh`) ghi `~/.ssh/config` ánh xạ từng router sang địa chỉ quản lý 172.20.20.x, dùng khóa `~/.ssh/id_ed25519`. Dự phòng: `ssh admin@172.20.20.11`, mật khẩu `admin`.

DNS nội bộ `viqora.lab` có tên dịch vụ (`web`, `www`, `ns1`, `inet`) và tên từng thiết bị (`may_chu_web.viqora.lab`, `router_tru_so.viqora.lab`…), BIND được đặt `check-names primary ignore` để chấp nhận dấu `_`.

Nhánh: `bao` (làm việc) → PR → `main` (ổn định). Mỗi lần push lên `bao`/`main` hoặc mở PR, GitHub Actions chạy workflow `lab_ci` (TC24).
