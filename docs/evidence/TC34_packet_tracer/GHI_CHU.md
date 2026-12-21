# TC34 – Mô hình Packet Tracer (21/12/2026, máy Shiro, Cisco Packet Tracer 9.2.0)

Sinh cấu hình bằng `python3 scripts/generate_configs.py`, rồi dán vào CLI của 6 router và 2 switch trong `packet_tracer/viqora.pkt`.

Không có lệnh nào báo lỗi, trừ các lệnh mà Packet Tracer không hỗ trợ:
- `neighbor ... description`
- `neighbor ... default-originate`

Hai lệnh này đã được bỏ khỏi template khi `bgp_policy: false`.

| Ảnh | Nội dung |
|---|---|
| viqora_pt_topology.png | Sơ đồ logic trong Packet Tracer: 6 router, 2 switch, 8 máy, 17 dây, tất cả cổng lên (xanh) |
| pt_ke_toan_ping_dns_tracert.jpg | Từ `may_ke_toan` (VLAN 10): ping máy chủ web, chi nhánh 1 và 2, Internet; `nslookup www.viqora.lab`; `tracert 198.51.100.10` khi nhà mạng 1 bị tắt (đi qua nhà mạng 2) |
| pt_web_browser.jpg | Web Browser `http://www.viqora.lab` hiện trang nội bộ |
| pt_bien_ospf_bgp.jpg | router_bien: `show ip ospf neighbor` (2 FULL), `show ip bgp summary` (2 phiên), `show ip bgp` (198.51.100.0/24 qua nhà mạng 1, dự phòng qua nhà mạng 2) |
| pt_failover_static.jpg | `shutdown` Gi0/2 (nhà mạng 1): tuyến mặc định chuyển sang `[250/0] via 203.0.113.5` |
| pt_bien_show_ip_route.jpg | Sau `no shutdown`: tuyến mặc định quay về 203.0.113.1, phiên BGP 203.0.113.1 lên lại |

Kết quả: **Đạt**.
