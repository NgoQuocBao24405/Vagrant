# Mô hình Packet Tracer – Công ty Cổ phần Viqora

> Công ty Cổ phần Viqora là tên giả định dùng cho đồ án, không liên quan doanh nghiệp có thật.

`viqora.pkt` là sơ đồ mạng của Viqora dựng trên thiết bị Cisco (Cisco Packet Tracer 9.2). Mọi thiết bị đều có cấu hình CLI thật, không chỉ là hình vẽ. Thiết bị, dây nối, dải IP, VLAN, OSPF, BGP và tuyến tĩnh giống hệt lab ContainerLab (`topology/viqora.clab.yml`). Cấu hình của cả hai được sinh từ một nguồn dữ liệu là `network/viqora.yml`; kiểm thử `TestLabKhopPacketTracer` báo lỗi nếu hai bên lệch nhau.

## 1. Mở và chạy

1. Mở `packet_tracer/viqora.pkt` bằng Cisco Packet Tracer 9.2 trở lên.
2. Chờ khoảng 30–60 giây để OSPF và BGP hội tụ. Có thể bấm nút tua nhanh (Fast Forward Time) để rút ngắn.
3. Đăng nhập console vào bất kỳ router hay switch nào:
   - tài khoản `quan_tri`
   - mật khẩu `Viqora@2026`, cũng là enable secret

   Mật khẩu này chỉ dùng cho mô hình của đồ án.

## 2. Thiết bị

| Thiết bị | Model | Vai trò |
|---|---|---|
| `router_tru_so` | 2911 + HWIC-1GE-SFP | Trụ sở. ABR nối area 0/1/2. Định tuyến liên VLAN (router-on-a-stick) |
| `router_bien` | 2911 + HWIC-1GE-SFP | Router biên. ABR area 0/1 + ASBR. eBGP AS65001 với hai nhà mạng |
| `router_chi_nhanh` | 2911 | Chi nhánh 1, area 1. Hai đường lên: trụ sở và router biên |
| `router_chi_nhanh_2` | 2911 + HWIC-1GE-SFP | Chi nhánh 2, area 2 (stub). Lên trụ sở bằng cáp quang |
| `router_nha_mang` | 2911 | Nhà mạng 1, AS65000, đường chính. Nối "Internet" 198.51.100.0/24 |
| `router_nha_mang_2` | 2911 + HWIC-1GE-SFP | Nhà mạng 2, AS65002, dự phòng (cáp quang) |
| `switch_tru_so` | 2960-24TT | Switch phòng ban: VLAN 10/11/12, trunk lên router và xuống switch máy chủ |
| `switch_may_chu` | 2960-24TT | Switch LAN máy chủ, VLAN 20 |
| `may_ke_toan`, `may_kinh_doanh`, `may_ky_thuat` | PC | Máy phòng ban (VLAN 10/11/12) |
| `may_tinh_chi_nhanh`, `may_tinh_chi_nhanh_2` | PC | Máy chi nhánh 1 và 2 |
| `may_chu_web` | Server | HTTP `web.viqora.lab` |
| `may_chu_dns` | Server | DNS miền `viqora.lab`. HTTP/HTTPS tắt |
| `may_ngoai_internet` | PC | Máy ngoài Internet 198.51.100.10 |

## 3. Cổng và dây nối

| Dây | Đầu A | Đầu B | Loại cáp | Mạng |
|---|---|---|---|---|
| day_tru_so_bien | router_tru_so Gi0/0 | router_bien Gi0/0 | đồng chéo | 10.0.0.0/30 (area 0) |
| day_tru_so_chi_nhanh | router_tru_so Gi0/1 | router_chi_nhanh Gi0/0 | đồng chéo | 10.0.0.4/30 (area 1) |
| day_bien_chi_nhanh | router_chi_nhanh Gi0/1 | router_bien Gi0/1 | đồng chéo | 10.0.0.8/30 (area 1) |
| day_tru_so_chi_nhanh_2 | router_tru_so Gi0/0/0 | router_chi_nhanh_2 Gi0/0/0 | **quang single-mode** | 10.0.0.12/30 (area 2 stub) |
| day_bien_nha_mang | router_bien Gi0/2 | router_nha_mang Gi0/0 | đồng chéo | 203.0.113.0/30 (eBGP) |
| day_bien_nha_mang_2 | router_bien Gi0/0/0 | router_nha_mang_2 Gi0/0/0 | **quang single-mode** | 203.0.113.4/30 (eBGP) |
| day_hai_nha_mang | router_nha_mang Gi0/2 | router_nha_mang_2 Gi0/0 | đồng chéo | 203.0.113.8/30 (eBGP) |
| day_trunk_tru_so | router_tru_so Gi0/2 | switch_tru_so Gi0/1 | đồng thẳng | trunk 10,11,12,20 |
| day_switch_may_chu | switch_tru_so Gi0/2 | switch_may_chu Gi0/1 | đồng chéo | trunk 20 |
| day_ke_toan / kinh_doanh / ky_thuat | switch_tru_so Fa0/1–0/3 | 3 máy phòng ban | đồng thẳng | access VLAN 10/11/12 |
| day_web / day_dns | switch_may_chu Fa0/1–0/2 | may_chu_web / may_chu_dns | đồng thẳng | access VLAN 20 |
| day_lan_chi_nhanh | router_chi_nhanh Gi0/2 | may_tinh_chi_nhanh | đồng chéo | 192.168.30.0/24 |
| day_lan_chi_nhanh_2 | router_chi_nhanh_2 Gi0/0 | may_tinh_chi_nhanh_2 | đồng chéo | 192.168.40.0/24 |
| day_nha_mang_internet | router_nha_mang Gi0/1 | may_ngoai_internet | đồng chéo | 198.51.100.0/24 |

Địa chỉ IP đầy đủ nằm ở `docs/ip_address_plan.md`. Máy tính đặt IP tĩnh `.100`, gateway `.1`, DNS 192.168.20.53.

## 4. Ràng buộc thiết kế và cách xử lý

| Ràng buộc | Cách xử lý (áp dụng cho cả lab lẫn mô hình) |
|---|---|
| Router 2911 chỉ có 3 cổng GigabitEthernet trên bo mạch (Gi0/0–Gi0/2) | LAN máy chủ là VLAN 20 đi chung trunk (`eth3.20` = `Gi0/2.20`), qua `switch_tru_so` xuống `switch_may_chu`. Cổng thứ tư (`eth4` = `Gi0/0/0`) dùng module HWIC-1GE-SFP + SFP GLC-LH-SMD, nối cáp quang single-mode tới chi nhánh 2 và nhà mạng 2 |
| BGP của Packet Tracer không hỗ trợ `prefix-list`, `route-map`, `neighbor description`, `neighbor default-originate` | Cả hai bên không dùng route-map. Nhà mạng chính là tuyến mặc định tĩnh `0.0.0.0/0 via 203.0.113.1` (AD 1), dự phòng là tuyến nổi `via 203.0.113.5` (AD 250). Mạng 198.51.100.0/24 học qua BGP, đường qua nhà mạng 1 có AS-path ngắn hơn. FRR cần thêm `no bgp ebgp-requires-policy` để trao đổi tuyến khi không có route-map như Cisco |
| Muốn gắn module phải tắt nguồn router | Đã tắt, gắn module, rồi bật lại. Module được lưu trong file .pkt |

Vì không lọc tuyến BGP, router_bien quảng bá lại cho mỗi nhà mạng cả tuyến học từ nhà mạng kia. Mạng thật cần lọc để công ty không thành đường trung chuyển giữa hai nhà mạng; đây là giới hạn chấp nhận của mô hình.

### Khác biệt còn lại do nền tảng

Thiết kế mạng giống nhau; các điểm dưới đây thuộc về phần mềm mô phỏng:

| Điểm | Lab ContainerLab (FRR) | Packet Tracer (Cisco IOS) |
|---|---|---|
| Tên cổng | `eth1`… | `Gi0/0`… (bảng ánh xạ ở `docs/ip_address_plan.md`) |
| OSPF trên dây giữa hai router | point-to-point (FULL/-) | broadcast mặc định (FULL/DR, FULL/BDR) |
| Native VLAN của trunk | gói không gắn thẻ bị bỏ (`vlan_default_pvid 0`) | native VLAN 999, không nằm trong danh sách cho phép |
| Bảo vệ thiết bị (enable secret, SSH v2, banner, portfast/bpduguard, tắt cổng thừa) | SSH bằng khóa; không có cổng thừa | cấu hình đầy đủ |
| Suy giảm liên kết, đo băng thông (TC22) | có (netem, iperf3) | không có công cụ |

## 5. Chuẩn vận hành đã cấu hình

- Mọi router và switch đều có:
  - `hostname` đúng tên thiết bị
  - `service password-encryption`
  - `enable secret`
  - user `quan_tri` privilege 15
  - banner cảnh báo
  - console `login local`
  - VTY chỉ cho SSH v2 (RSA 1024)
  - `no ip domain-lookup`
- Trên switch:
  - VLAN 999 `khong_dung` làm native VLAN cho trunk
  - Trunk chỉ cho phép đúng VLAN cần dùng, có `switchport nonegotiate`
  - Cổng access bật `portfast` + `bpduguard`
  - Mọi cổng không dùng: `shutdown` và đưa vào VLAN 999
- Trên router:
  - Cổng LAN và sub-interface VLAN là `passive-interface` trong OSPF
  - Area 2 là stub
  - router_bien phát tuyến mặc định vào OSPF (`default-information originate`)
- DNS server chỉ chạy dịch vụ DNS. Web server chạy HTTP.

## 6. Kiểm tra trong Packet Tracer (đã chạy ngày 21/12/2026)

| Kiểm tra | Lệnh / thao tác | Kết quả |
|---|---|---|
| Liên VLAN | `may_ke_toan` → `ping 192.168.20.10` | Đạt (TTL 127) |
| Hai chi nhánh | `ping 192.168.30.100`, `ping 192.168.40.100` | Đạt (TTL 126) |
| Ra Internet | `ping 198.51.100.10` | Đạt (TTL 125, qua nhà mạng 1) |
| DNS | `nslookup www.viqora.lab` | `web.viqora.lab` 192.168.20.10, alias www |
| Web | Web Browser `http://www.viqora.lab` | Hiện trang "Cong ty Co phan Viqora - Mang noi bo" |
| OSPF | router_bien `show ip ospf neighbor` | 2 láng giềng FULL (10.255.0.1, 10.255.0.2) |
| BGP | router_bien `show ip bgp summary` | 2 phiên lên (203.0.113.1 AS65000, 203.0.113.5 AS65002) |
| Dự phòng nhà mạng | router_bien `interface g0/2` → `shutdown` | Tuyến mặc định chuyển sang `[250/0] via 203.0.113.5`. `tracert 198.51.100.10` từ may_ke_toan đi qua nhà mạng 2. Sau đó `no shutdown` để trả lại |

## 7. Sửa cấu hình

Không sửa tay các file trong `packet_tracer/configs/`. Hãy sửa `network/viqora.yml` hoặc `templates/ios_*.j2`, rồi chạy:

```
python3 scripts/generate_configs.py
```

Sau đó dán file `.txt` tương ứng vào tab CLI của thiết bị. Lệnh `!` là chú thích, Packet Tracer bỏ qua. Kiểm thử TC34 (`tests/test_generate_configs.py`) kiểm tra rằng cấu hình sinh ra:
- chỉ dùng cổng có thật trên 2911
- đặt VLAN access đúng với IP của máy
- có đủ chuẩn bảo mật
