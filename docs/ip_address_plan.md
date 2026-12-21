# Quy hoạch địa chỉ IP – Công ty Cổ phần Viqora

> Tên giả định dùng cho đồ án, không liên quan doanh nghiệp có thật.
> File này SINH TỰ ĐỘNG từ `network/viqora.yml` bằng `scripts/generate_configs.py` – muốn đổi thì sửa file dữ liệu rồi chạy lại bộ sinh.

## Hạ tầng

| Mạng | Dải | Ghi chú |
|---|---|---|
| VirtualBox NAT (NIC1) | 10.0.2.0/24 | máy ảo ra Internet; SSH qua 127.0.0.1:2222 |
| Host-only (NIC2) | 192.168.56.0/24 | Windows .1, máy ảo `may-ao-lab` .10 |
| Quản lý ContainerLab `clab` | 172.20.20.0/24 | gateway 172.20.20.1 = máy ảo |

## VLAN trụ sở

| VLAN | Tên | Phòng ban | Dải | Gateway |
|---|---|---|---|---|
| 10 | `ke_toan` | Kế toán | 192.168.10.0/24 | router_tru_so eth3.10 |
| 11 | `kinh_doanh` | Kinh doanh | 192.168.11.0/24 | router_tru_so eth3.11 |
| 12 | `ky_thuat` | Kỹ thuật | 192.168.12.0/24 | router_tru_so eth3.12 |
| 20 | `may_chu` | Máy chủ | 192.168.20.0/24 | router_tru_so eth3.20 |

## Dây nối

Lab ContainerLab và mô hình Packet Tracer dùng cùng danh sách dây này; hai cột cuối là tên cổng trên thiết bị Cisco.

| Tên dây | Đầu A (lab) | Đầu B (lab) | Vai trò | Cổng A (Packet Tracer) | Cổng B (Packet Tracer) |
|---|---|---|---|---|---|
| `day_tru_so_bien` | router_tru_so eth1 | router_bien eth1 | OSPF area 0 | Gi0/0 | Gi0/0 |
| `day_tru_so_chi_nhanh` | router_tru_so eth2 | router_chi_nhanh eth1 | OSPF area 1 (đường chính chi nhánh 1) | Gi0/1 | Gi0/0 |
| `day_bien_chi_nhanh` | router_chi_nhanh eth2 | router_bien eth2 | OSPF area 1 (đường dự phòng chi nhánh 1) | Gi0/1 | Gi0/1 |
| `day_tru_so_chi_nhanh_2` | router_tru_so eth4 | router_chi_nhanh_2 eth1 | OSPF area 2 stub | Gi0/0/0 | Gi0/0/0 |
| `day_bien_nha_mang` | router_bien eth3 | router_nha_mang eth1 | eBGP AS65001–AS65000 (nhà mạng 1, chính) | Gi0/2 | Gi0/0 |
| `day_bien_nha_mang_2` | router_bien eth4 | router_nha_mang_2 eth1 | eBGP AS65001–AS65002 (nhà mạng 2, dự phòng) | Gi0/0/0 | Gi0/0/0 |
| `day_hai_nha_mang` | router_nha_mang eth3 | router_nha_mang_2 eth2 | eBGP AS65000–AS65002 (giữa hai nhà mạng) | Gi0/2 | Gi0/0 |
| `day_trunk_tru_so` | router_tru_so eth3 | switch_tru_so eth1 | Trunk 802.1Q VLAN 10/11/12/20 | Gi0/2 | Gi0/1 |
| `day_ke_toan` | switch_tru_so eth2 | may_ke_toan eth1 | Access VLAN 10 | Fa0/1 | Fa0 |
| `day_kinh_doanh` | switch_tru_so eth3 | may_kinh_doanh eth1 | Access VLAN 11 | Fa0/2 | Fa0 |
| `day_ky_thuat` | switch_tru_so eth4 | may_ky_thuat eth1 | Access VLAN 12 | Fa0/3 | Fa0 |
| `day_switch_may_chu` | switch_tru_so eth5 | switch_may_chu eth1 | Trunk 802.1Q VLAN 20 (máy chủ) | Gi0/2 | Gi0/1 |
| `day_web` | switch_may_chu eth2 | may_chu_web eth1 | Access VLAN 20 | Fa0/1 | Fa0 |
| `day_dns` | switch_may_chu eth3 | may_chu_dns eth1 | Access VLAN 20 | Fa0/2 | Fa0 |
| `day_lan_chi_nhanh` | router_chi_nhanh eth3 | may_tinh_chi_nhanh eth1 | LAN chi nhánh 1 | Gi0/2 | Fa0 |
| `day_lan_chi_nhanh_2` | router_chi_nhanh_2 eth2 | may_tinh_chi_nhanh_2 eth1 | LAN chi nhánh 2 | Gi0/0 | Fa0 |
| `day_nha_mang_internet` | router_nha_mang eth2 | may_ngoai_internet eth1 | "Internet" | Gi0/1 | Fa0 |

## Router

| Router | Vai trò | Loopback / router-id | Quản lý | Cổng: địa chỉ |
|---|---|---|---|---|
| `router_tru_so` | Router trụ sở: ABR nối area 0/1/2, định tuyến liên VLAN | 10.255.0.1 | 172.20.20.11 | eth1 10.0.0.1/30; eth2 10.0.0.5/30; eth3.10 192.168.10.1/24; eth3.11 192.168.11.1/24; eth3.12 192.168.12.1/24; eth3.20 192.168.20.1/24; eth4 10.0.0.13/30 |
| `router_chi_nhanh` | Router chi nhánh 1 (area 1, hai đường lên: trụ sở và router biên) | 10.255.0.2 | 172.20.20.12 | eth1 10.0.0.6/30; eth2 10.0.0.9/30; eth3 192.168.30.1/24 |
| `router_chi_nhanh_2` | Router chi nhánh 2 (area 2 stub, một đường lên trụ sở) | 10.255.0.5 | 172.20.20.15 | eth1 10.0.0.14/30; eth2 192.168.40.1/24 |
| `router_bien` | Router biên: ABR (area 0/1) + ASBR, BGP với hai nhà mạng | 10.255.0.3 | 172.20.20.13 | eth1 10.0.0.2/30; eth2 10.0.0.10/30; eth3 203.0.113.2/30; eth4 203.0.113.6/30 |
| `router_nha_mang` | Nhà mạng 1 (ISP, AS65000): đường chính, nối mạng Internet giả lập | 10.255.0.4 | 172.20.20.14 | eth1 203.0.113.1/30; eth2 198.51.100.1/24; eth3 203.0.113.9/30 |
| `router_nha_mang_2` | Nhà mạng 2 (ISP, AS65002): đường dự phòng | 10.255.0.6 | 172.20.20.16 | eth1 203.0.113.5/30; eth2 203.0.113.10/30 |

## Máy tính và máy chủ

| Thiết bị | Vai trò | Địa chỉ | Gateway | Quản lý |
|---|---|---|---|---|
| `may_ke_toan` | Máy tính phòng Kế toán (VLAN 10) | 192.168.10.100/24 | 192.168.10.1 | 172.20.20.21 |
| `may_kinh_doanh` | Máy tính phòng Kinh doanh (VLAN 11) | 192.168.11.100/24 | 192.168.11.1 | 172.20.20.23 |
| `may_ky_thuat` | Máy tính phòng Kỹ thuật (VLAN 12) | 192.168.12.100/24 | 192.168.12.1 | 172.20.20.24 |
| `may_tinh_chi_nhanh` | Máy tính chi nhánh 1 | 192.168.30.100/24 | 192.168.30.1 | 172.20.20.22 |
| `may_tinh_chi_nhanh_2` | Máy tính chi nhánh 2 | 192.168.40.100/24 | 192.168.40.1 | 172.20.20.25 |
| `may_ngoai_internet` | Máy ngoài Internet | 198.51.100.10/24 | 198.51.100.1 | 172.20.20.41 |
| `may_chu_web` | Máy chủ Web nội bộ (Nginx) | 192.168.20.10/24 | 192.168.20.1 | 172.20.20.31 |
| `may_chu_dns` | Máy chủ DNS nội bộ (BIND9) | 192.168.20.53/24 | 192.168.20.1 | 172.20.20.32 |

## BGP

| Router | AS | Láng giềng |
|---|---|---|
| `router_bien` | 65001 | 203.0.113.1 AS65000 (router_nha_mang AS65000 (duong chinh)) |
| `router_bien` | 65001 | 203.0.113.5 AS65002 (router_nha_mang_2 AS65002 (du phong)) |
| `router_nha_mang` | 65000 | 203.0.113.2 AS65001 (router_bien AS65001 (Viqora)) |
| `router_nha_mang` | 65000 | 203.0.113.10 AS65002 (router_nha_mang_2 AS65002 (doi tac)) |
| `router_nha_mang_2` | 65002 | 203.0.113.6 AS65001 (router_bien AS65001 (Viqora)) |
| `router_nha_mang_2` | 65002 | 203.0.113.9 AS65000 (router_nha_mang AS65000 (doi tac)) |

## Tuyến tĩnh (chọn nhà mạng)

| Router | Đích | Qua | Khoảng cách quản trị | Ghi chú |
|---|---|---|---|---|
| `router_bien` | 0.0.0.0/0 | 203.0.113.1 | 1 | nha mang 1 (duong chinh) |
| `router_bien` | 0.0.0.0/0 | 203.0.113.5 | 250 | nha mang 2 (du phong) |

## Tên miền `viqora.lab`

Tên dịch vụ: `ns1` → 192.168.20.53 · `web` → 192.168.20.10 · `www` → web · `inet` → 198.51.100.10
Mỗi máy và router còn có tên trùng đúng tên thiết bị, ví dụ `may_chu_web.viqora.lab`, `router_tru_so.viqora.lab` (loopback).
