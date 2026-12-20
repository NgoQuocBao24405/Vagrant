# Ghi chú lần đo chính thức lab Viqora – 21/12/2026

- Commit đo: `753ecbf` (nhánh `bao`), containerlab 0.82.0
- Máy thật: Shiro (Windows 11, VirtualBox), VM `may-ao-lab` 4 vCPU / 6 GiB RAM
- `vagrant up` lạnh: 42,6 s; `deploy_network.sh`: 21,0 s (PASS)
- Chạy từ 01:00 đến 02:42 (giờ VN); test FAIL được chạy lại 1 lần, ghi cả hai lần
- Đầu ra thô: các tệp `*.lan1.log` / `*.lan2.log` và `tong_hop.txt` trong thư mục này

## Kết quả từng bộ test

| Bộ test | TC | Lần 1 | Lần 2 | Số đo chính |
|---|---|---|---|---|
| test_smoke.sh | – | FAIL (1 mục: default route O E2 trên router_chi_nhanh) | PASS | |
| test_lab_operations.sh | TC10–TC13, TC18, TC19 | PASS | – | |
| test_network_functions.sh | TC13–TC17 | FAIL (TC16: ping 52/56 chiều) | PASS (56/56) | |
| test_vlan_segmentation.sh | TC29 | PASS | – | |
| test_ospf_multi_area.sh | TC30 | PASS | – | |
| test_isp_redundancy.sh | TC31, TC32 | PASS | – | TC32: gián đoạn khi chuyển nhà mạng 13,8 s |
| test_config_generation.sh | TC28, TC33 | PASS | – | |
| test_link_failure.sh | TC20, TC21 | PASS | – | TC20: 0,0 / 0,0 / 0,0 s; TC21 timer mặc định 38,0 / 30,6 / 29,8 s, timer 1/4 3,8 / 3,0 / 3,4 s |
| test_link_degradation.sh | TC22 | PASS | – | RTT 0,069 → 52,594 ms; mất gói 1 %; thông lượng 11130,3 → 0,94 Mbit/s |
| test_packet_capture.sh | TC23 | PASS | – | |
| test_reproducibility.sh | TC25, TC26 | TC25 FAIL, TC26 PASS | TC25 FAIL, TC26 PASS | TC25: 1/3 chu kỳ đạt 100 % (TC16 mất 51–53/56 chiều ping ở các chu kỳ lỗi); dựng lab + hội tụ: lần 1 295,2 / 22,7 / 22,6 s, lần 2 22,8 / 22,4 / 22,9 s. TC26: RAM container lab 211 MiB |
| export_offline_images.sh + test_offline_deploy.sh | TC26 (offline) | PASS | – | |
| test_evidence_coverage.sh | TC27 | FAIL (31/32, thiếu TC01) | FAIL (31/32, thiếu TC01) | Repo chưa từng có bằng chứng TC01 |

## Điều kiện đo: CPU của máy ảo bị kẹt

VirtualBox không dùng được VT-x (Memory Integrity/VBS của Windows đang bật), nên chạy ở chế độ NEM trên Hyper-V
(`VBox.log`: "HMR3Init: Attempting fall back to NEM: VT-x is not available").

Console của VM ghi nhận nhiều lần CPU bị kẹt (rcu stall / soft lockup) trong lúc đo, theo thời gian chạy của VM
(VM khởi động khoảng 01:00):

| Thời gian chạy VM | Khoảng giờ VN | Mô tả |
|---|---|---|
| 489 s | ~01:08 | rcu stall, kthread bị đói ~246 s; systemd watchdog timeout |
| 2717 s | ~01:45 | rcu self-detected stall, rất dài |
| 3901 s | ~02:05 | rcu stall ~237 s |
| 4691 s | ~02:18 | rcu stall ~108 s |
| 5365 s | ~02:29 | rcu stall ~291 s |

Một lần đo trước đó (00:34) bị hỏng hẳn vì soft lockup (CPU kẹt 455 s) và đã được khởi động lại từ đầu.

Các số đo thời gian (gián đoạn, hội tụ, thời lượng test, thông lượng) có thể bị ảnh hưởng bởi các lần kẹt này,
ví dụ chu kỳ 1 của TC25 lần 1 mất 295,2 s so với ~22,6 s ở các chu kỳ khác. Kết quả dạng có/không về chức năng
(OSPF, BGP, VLAN, DNS/HTTP, cấu hình) ít bị ảnh hưởng.

## Ảnh chụp trạng thái (HINH_*.txt)

Các tệp `HINH_39_deploy.txt`, `HINH_311_ospf.txt`, `HINH_bgp.txt`, `HINH_vlan.txt` được chụp lúc kết thúc lần đo,
khoảng 30 s sau khi test offline dựng lại lab, nên thời gian Up của các phiên OSPF/BGP còn ngắn.
