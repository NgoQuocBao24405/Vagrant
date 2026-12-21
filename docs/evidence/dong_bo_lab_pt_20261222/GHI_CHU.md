# Đo lại lab sau khi đồng bộ với mô hình Packet Tracer – 22/12/2026

- Mã được đo: commit `acedc4a` (nhánh `bao`), containerlab 0.82.0, VM `may-ao-lab` 4 vCPU / 6 GiB RAM.
- Các bộ test chạy lần lượt vì dùng chung một lab. Giờ trong log là UTC (giờ VN = UTC + 7).

| Test | Kết quả |
|---|---|
| TC10–TC13, TC18, TC19 | PASS (16 container, switch_may_chu 3 cổng) |
| test_smoke.sh | PASS 15/15 |
| TC13–TC17 | PASS (TC16: 56/56 chiều) |
| TC23 | PASS (DNS/HTTP bắt trên eth3.20) |
| TC28, TC33 | PASS (33 unittest; 6 router khớp cấu hình sinh ra) |
| TC29, TC30 | PASS |
| TC31 | PASS lần 1, 2, 4; FAIL lần 3 |
| TC32 | FAIL lần 1, 2, 3; PASS lần 4 |
| TC34 | Phần unittest PASS (nằm trong TC28). Chưa mở lại `viqora.pkt` trong Packet Tracer để kiểm tra |

Chưa đo lại trên thiết kế mới: TC20, TC21, TC22, TC25, TC26.

## TC31/TC32: bốn lần chạy

| Lần | Thư mục | TC31 | TC32 | Máy ảo đứng hình |
|---|---|---|---|---|
| 1 | (thư mục này) | PASS | FAIL | 129 s, theo `VBox.log` (lần này chưa có bộ dò) |
| 2 | `lan2_isp` | PASS | FAIL | 36,4 s và 205,5 s |
| 3 | `lan3_isp_giu_cpu_thuc` | FAIL | FAIL | 238,4 s ngay trước khi test bắt đầu |
| 4 | `lan4_isp` | PASS | PASS, mất 0/300 gói | không (ngưỡng dò 1,5 s) |

VirtualBox chạy ở chế độ NEM (Memory Integrity/VBS của Windows đang bật) nên có lúc cả máy ảo ngừng chạy. Khi đó OSPF
quá hạn dead interval 40 s, chi nhánh mất tuyến và phải hội tụ lại. Ở cả bốn lần, bước chuyển sang 203.0.113.5
(AD 250) và quay về 203.0.113.1 (AD 1) đều đúng.

Từ lần 2 có bộ dò ghi `nhay_gio.log`. Tiêu chí đặt ra trước lần 4: chỉ tính lần chạy mà máy ảo không đứng quá 1,5 s,
bất kể PASS hay FAIL. Lần 3 thử giữ vCPU luôn bận để tránh lỗi nhưng không có tác dụng.

"Gián đoạn 0,0 s" nghĩa là không mất gói nào với chu kỳ ping 0,2 s, chỉ đo một lần hợp lệ. Test rút dây ngay tại router_bien
nên cổng xuống tức thì. Nếu nhà mạng 1 hỏng mà cổng vẫn lên thì tuyến tĩnh không tự chuyển; đây là giới hạn của
floating static, giống nhau ở lab và Packet Tracer.

## Lần chạy dở 21/12/2026

`../dong_bo_lab_pt_20261221/` là lần chạy trước khi commit, bị dừng giữa chừng. TC16 khi đó FAIL (51/56 chiều), chưa có
bộ dò nên không kết luận chắc nguyên nhân. Lần đo này TC16 đạt 56/56.
