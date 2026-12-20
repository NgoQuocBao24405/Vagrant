# Giả lập và mô phỏng hạ tầng mạng dưới dạng mã

Đồ án chuyên ngành (HUTECH, Mạng máy tính). Toàn bộ phòng lab mạng của "Công ty Cổ phần Viqora" được mô tả bằng mã:

- **Vagrant + VirtualBox** dựng VM Ubuntu 24.04 `may-ao-lab` (lớp hạ tầng).
- **Docker Engine** trong VM chạy mọi thiết bị dưới dạng container (lớp thực thi).
- **containerlab** đọc file YAML để nối các container thành topology mạng (lớp mô hình).
- **FRR** chạy OSPF hai vùng và eBGP trên 4 router; **BIND9** và **Nginx** là dịch vụ DNS/Web.

```
Windows (Vagrant, VirtualBox, Git)
 └─ VM may-ao-lab 192.168.56.10 (Ubuntu 24.04, Docker, containerlab)
     └─ lab "viqora": router_tru_so, router_chi_nhanh, router_bien, router_nha_mang (FRR) · may_tinh_tru_so, may_tinh_chi_nhanh, may_ngoai_internet · may_chu_web, may_chu_dns · switch_may_chu
```

## Yêu cầu máy

| Thành phần | Phiên bản |
|---|---|
| Windows 10/11 64-bit, RAM ≥ 8 GB, ổ trống ≥ 40 GB | |
| VirtualBox | 7.2.x (đã thử 7.2.22) |
| Vagrant | 2.4.9 |
| Git | bất kỳ, đặt `core.autocrlf input` |

Kiểm tra nhanh: `powershell -ExecutionPolicy Bypass -File .\scripts\check_windows_prerequisites.ps1`

## Chạy nhanh (5 lệnh)

```powershell
# Windows PowerShell
git clone -b main https://github.com/NgoQuocBao24405/Vagrant.git D:\Vagrant
cd D:\Vagrant
vagrant up          # lần đầu 10–20 phút: cài Docker, containerlab, build image
vagrant ssh
```
```bash
# Trong VM (tự vào /vagrant)
./scripts/deploy_network.sh && ./tests/test_smoke.sh
```

Máy yếu: `$env:LAB_CPUS=2; $env:LAB_MEM=4096; vagrant up`

## Thao tác hằng ngày

| Việc | Lệnh (trong VM, thư mục /vagrant) |
|---|---|
| Dựng lab | `./scripts/deploy_network.sh` |
| Kiểm tra lab | `./tests/test_smoke.sh` |
| Vào router bằng SSH (không cần mật khẩu) | `ssh router_tru_so` (hoặc router_chi_nhanh, router_bien, router_nha_mang) |
| Vào router (CLI FRR) | `docker exec -it router_tru_so vtysh` |
| Vào máy client | `docker exec -it may_tinh_chi_nhanh bash` |
| Lưu cấu hình đã sửa trên router | `./scripts/backup_router_configs.sh` rồi commit trên Windows |
| Sửa file trong `configs/` rồi áp dụng | `./scripts/destroy_network.sh && ./scripts/deploy_network.sh` |
| Gỡ lab | `./scripts/destroy_network.sh` |
| Tắt VM (trên Windows) | `vagrant halt` |

## Cấu trúc repo

```
Vagrantfile              VM may-ao-lab
scripts/                 check_windows_prerequisites.ps1, archive_vagrant_box.ps1 (Windows) · provision_lab_host.sh, deploy_network.sh, backup_router_configs.sh, destroy_network.sh, setup_router_ssh.sh (VM)
boxes/metadata.json      catalog box cục bộ (file .box để ngoài Git)
docker/                  Dockerfile web/dns + compose.yaml chạy thử
configs/                 cấu hình router FRR và DNS – nguồn sự thật
topology/viqora.clab.yml   topology lab
tests/test_smoke.sh  13 phép kiểm tra PASS/FAIL
tests/                   bộ kiểm thử TC05–TC27 (bảng ở mục Kiểm thử)
.github/workflows/       CI lab_ci.yml (TC24)
docs/                    hướng dẫn từng bước, IP plan, nhật ký tuần, bằng chứng
```

## Kiểm thử

Bằng chứng ghi vào `docs/evidence/TCxx_*.log`, số đo gom vào `docs/evidence/so_lieu_do.csv`.

| Script | Test case | Nội dung | Thời gian |
|---|---|---|---|
| `tests/test_vagrant_lifecycle.ps1` (Windows) | TC05, TC06, NFR01 | snapshot save/restore; thêm box từ catalog `file://`, checksum sai bị từ chối; đo `vagrant up` | ~3 phút |
| `tests/test_smoke.sh` | – | 13 phép kiểm tra nhanh OSPF/BGP/ping/DNS/HTTP | ~10 s |
| `tests/test_network_functions.sh` | TC13–TC17 | OSPF hai vùng, eBGP, eBGP không chính sách (RFC 8212), ma trận ping + traceroute, DNS/Web | 1–6 phút |
| `tests/test_link_failure.sh` | TC20, TC21 | rút dây; lỗi im lặng với timer OSPF mặc định và 1/4 s | ~9 phút |
| `tests/test_link_degradation.sh` | TC22 | netem: trễ, jitter, mất gói, giới hạn băng thông (iperf3) | ~2 phút |
| `tests/test_packet_capture.sh` | TC23 | bắt gói OSPF, BGP, DNS, HTTP ra tệp `.pcap` | ~1 phút |
| `tests/test_reproducibility.sh` | TC25, TC26 | 3 chu kỳ gỡ → dựng → kiểm thử (NFR02, NFR04); RAM/CPU (NFR03) | ~5 phút |
| `scripts/export_offline_images.sh` + `tests/test_offline_deploy.sh` | TC26 (NFR05) | đóng gói image, cắt Internet, nạp lại image và dựng lab | ~3 phút |
| `tests/test_evidence_coverage.sh` | TC27 | mỗi test case có tệp bằng chứng | vài giây |
| `.github/workflows/lab_ci.yml` | TC24 | CI: dựng lab trên runner Ubuntu, chạy TC13–TC17; job thứ hai cố ý cấu hình sai và phải bị phát hiện | vài phút |

Hàm dùng chung: `tests/lib/test_helpers.sh`. Chạy trong VM: `cd /vagrant && ./tests/<tên script>.sh`.

## Tên thiết bị và SSH

Tên container = tên node (topology đặt `prefix: ""`), containerlab tự thêm chúng vào `/etc/hosts` của VM.
Router: `router_tru_so`, `router_chi_nhanh`, `router_bien`, `router_nha_mang`. Máy: `may_tinh_tru_so`, `may_tinh_chi_nhanh`, `may_chu_web`, `may_chu_dns`, `may_ngoai_internet`. Switch: `switch_may_chu`.

```bash
ssh router_tru_so                              # vào vtysh của router, không hỏi mật khẩu
ssh router_tru_so "show ip ospf neighbor"      # chạy một lệnh rồi thoát
```

`scripts/setup_router_ssh.sh` (gọi từ `provision_lab_host.sh` và `deploy_network.sh`) tạo khóa `~/.ssh/id_ed25519` cho user vagrant và khối `Host router-...` trong `~/.ssh/config` (User admin, bỏ kiểm tra host key). Khi deploy, containerlab chép `~/.ssh/*.pub` vào `/home/admin/.ssh/authorized_keys` của router. Dự phòng: `ssh admin@router_tru_so`, mật khẩu `admin`.

Từ Windows vào VM: `ssh may-ao-lab` (hoặc `vagrant ssh`). Bảng đổi tên cũ → mới: cuối [docs/ip_address_plan.md](docs/ip_address_plan.md).

Nhánh: `bao` (làm việc) → PR → `main` (ổn định). Mỗi lần push lên `bao`/`main` hoặc mở PR, GitHub Actions chạy workflow `lab_ci` (TC24).

Bảng IP: [docs/ip_address_plan.md](docs/ip_address_plan.md)
