# Kế hoạch địa chỉ IP – lab "viqora"

Nguồn sự thật duy nhất: mọi `frr.conf`, lệnh `exec` trong topology và zone DNS đều suy ra từ bảng này.

## Hạ tầng

| Mạng | Dải | Ghi chú |
|---|---|---|
| VirtualBox NAT (NIC1) | 10.0.2.0/24 | VM ra Internet; SSH qua 127.0.0.1:2222 |
| Host-only (NIC2) | 192.168.56.0/24 | Windows .1, VM `may-ao-lab` .10 |
| Mgmt containerlab `clab` | 172.20.20.0/24 | GW 172.20.20.1 = VM |
| Compose `svc-test` | Docker tự cấp | chỉ để chạy thử |

## Liên kết

| Tên dây | Đầu A | Đầu B | Mạng | Vai trò |
|---|---|---|---|---|
| day_tru_so_bien | router_tru_so eth1 10.0.0.1/30 | router_bien eth1 10.0.0.2/30 | 10.0.0.0/30 | OSPF area 0 |
| day_tru_so_chi_nhanh | router_tru_so eth2 10.0.0.5/30 | router_chi_nhanh eth1 10.0.0.6/30 | 10.0.0.4/30 | OSPF area 1 (đường chính Branch–HQ) |
| day_bien_chi_nhanh | router_chi_nhanh eth2 10.0.0.9/30 | router_bien eth2 10.0.0.10/30 | 10.0.0.8/30 | OSPF area 1 (dự phòng, ra Internet) |
| day_bien_nha_mang | router_bien eth3 203.0.113.2/30 | router_nha_mang eth1 203.0.113.1/30 | 203.0.113.0/30 | eBGP AS65001 ↔ AS65000 |
| day_lan_tru_so | router_tru_so eth3 192.168.10.1/24 | may_tinh_tru_so eth1 .100 | 192.168.10.0/24 | LAN HQ người dùng |
| day_tru_so_switch | router_tru_so eth4 192.168.20.1/24 | switch_may_chu sw_tru_so | 192.168.20.0/24 | LAN HQ máy chủ |
| day_web_switch | may_chu_web eth1 192.168.20.10/24 | switch_may_chu sw_web | 192.168.20.0/24 | Web |
| day_dns_switch | may_chu_dns eth1 192.168.20.53/24 | switch_may_chu sw_dns | 192.168.20.0/24 | DNS |
| day_lan_chi_nhanh | router_chi_nhanh eth3 192.168.30.1/24 | may_tinh_chi_nhanh eth1 .100 | 192.168.30.0/24 | LAN Branch |
| day_nha_mang_internet | router_nha_mang eth2 198.51.100.1/24 | may_ngoai_internet eth1 .10 | 198.51.100.0/24 | "Internet" |

## Node

| Node | Image | Mgmt | Loopback / IP | Vai trò |
|---|---|---|---|---|
| router_tru_so | FRR 10.7.1 | 172.20.20.11 | 10.255.0.1 | ABR (area 0/1) |
| router_chi_nhanh | FRR 10.7.1 | 172.20.20.12 | 10.255.0.2 | router trong area 1 |
| router_bien | FRR 10.7.1 | 172.20.20.13 | 10.255.0.3 | ABR + ASBR, eBGP AS65001 |
| router_nha_mang | FRR 10.7.1 | 172.20.20.14 | 10.255.0.4 | ISP AS65000, phát default |
| may_tinh_tru_so | netshoot v0.16 | 172.20.20.21 | 192.168.10.100 | client HQ, iperf3 server |
| may_tinh_chi_nhanh | netshoot v0.16 | 172.20.20.22 | 192.168.30.100 | client Branch |
| may_ngoai_internet | netshoot v0.16 | 172.20.20.41 | 198.51.100.10 | máy "Internet" |
| may_chu_web | viqora/web:1.0 | 172.20.20.31 | 192.168.20.10 | Nginx |
| may_chu_dns | viqora/dns:1.0 | 172.20.20.32 | 192.168.20.53 | BIND9, zone viqora.lab |

## Zone viqora.lab

Tên dịch vụ: `ns1` 192.168.20.53 · `web` 192.168.20.10 · `www` → web · `inet` 198.51.100.10

Tên thiết bị: `may_chu_dns` .20.53 · `may_chu_web` .20.10 · `may_tinh_tru_so` 192.168.10.100 · `may_tinh_chi_nhanh` 192.168.30.100 · `may_ngoai_internet` 198.51.100.10 · `router_tru_so/router_chi_nhanh/router_bien` 10.255.0.1/2/3

## Bảng đổi tên (17/11/2026)

Tên cũ chỉ còn trong các file bằng chứng `docs/evidence/` ghi trước ngày đổi.

| Loại | Tên cũ | Tên mới |
|---|---|---|
| Router trụ sở (ABR) | r-hq | router_tru_so |
| Router chi nhánh | r-br | router_chi_nhanh |
| Router biên (ABR + ASBR) | r-edge | router_bien |
| Router nhà mạng (ISP) | r-isp | router_nha_mang |
| Máy tính trụ sở | pc-hq1 | may_tinh_tru_so |
| Máy tính chi nhánh | pc-br1 | may_tinh_chi_nhanh |
| Máy chủ web | srv-web | may_chu_web |
| Máy chủ DNS | srv-dns | may_chu_dns |
| Máy ngoài Internet | inet-host | may_ngoai_internet |
| Switch LAN máy chủ (bridge) | br-srv | switch_may_chu |
| Cổng bridge | p1-rhq / p2-web / p3-dns | sw_tru_so / sw_web / sw_dns |
| Tên container | clab-viqora-&lt;node&gt; | &lt;node&gt; (topology đặt `prefix: ""`) |
| Dây | L01 | day_tru_so_bien |
| Dây | L02 | day_tru_so_chi_nhanh |
| Dây | L03 | day_bien_chi_nhanh |
| Dây | L04 | day_bien_nha_mang |
| Dây | L05 | day_lan_tru_so |
| Dây | L06 | day_tru_so_switch |
| Dây | L07 | day_web_switch |
| Dây | L08 | day_dns_switch |
| Dây | L09 | day_lan_chi_nhanh |
| Dây | L10 | day_nha_mang_internet |
| Máy ảo (VM) | clab-host | may-ao-lab |
| Script | scripts/deploy.sh | scripts/deploy_network.sh |
| Script | scripts/destroy.sh | scripts/destroy_network.sh |
| Script | scripts/save.sh | scripts/backup_router_configs.sh |
| Script | scripts/provision.sh | scripts/provision_lab_host.sh |
| Script | scripts/host-check.ps1 | scripts/check_windows_prerequisites.ps1 |
| Script | scripts/box-archive.ps1 | scripts/archive_vagrant_box.ps1 |
| Script (mới) | – | scripts/setup_router_ssh.sh |
| Tài liệu | docs/ip-plan.md | docs/ip_address_plan.md |
| Tài liệu | docs/weekly-log.md | docs/weekly_log.md |
