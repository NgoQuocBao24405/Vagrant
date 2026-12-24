# Đo lại TC20–22, TC25–27 trên thiết kế hiện tại – đêm 22–23/12/2026 (DỞ DANG)

- Mã được đo: commit `579bb6f` (nhánh `bao`), containerlab 0.82.0, VM `may-ao-lab` 4 vCPU / 6 GiB RAM, VirtualBox chạy ở chế độ NEM.
- Giờ trong log là UTC (giờ VN = UTC + 7). Script chạy: `chay_do.sh`, sau khi máy ảo treo thì chạy tiếp bằng `chay_do_tiep.sh`.
- Bộ dò máy ảo đứng hình `nhay.py` (ngưỡng 1,5 s) ghi vào `nhay_gio.log` và `nhay_gio_tiep.log`.
- Lần chạy bị dừng giữa chừng lúc 06:42 ngày 23/12 theo yêu cầu, nên chưa có kết quả TC25 lần 2, TC26 offline, TC27 và các tệp HINH_*.

## Kết quả đã có

| Hạng mục | Kết quả | Số đo |
|---|---|---|
| `vagrant up` lạnh | – | 49,2 s (`vagrant_up_lanh.txt`) |
| Deploy ngay sau up lạnh | rc 0 | 31,0 s; OSPF/BGP hội tụ 31,8 s (`lan0_loi_script/`) |
| Deploy lần 2 | rc 0 | 29,5 s; OSPF/BGP hội tụ 30,3 s |
| test_smoke.sh | PASS | |
| TC20 | PASS | gián đoạn 0,0 / 0,0 / 0,0 s |
| TC21 | PASS | timer mặc định 22,4 / 13,0 / 13,4 s; timer 1/4 3,8 / 3,0 / 3,2 s |
| TC22 lần 1 (`lan1_link_degradation/`) | FAIL | RTT 0,068 → 53,494 ms; mất gói 5 %; thông lượng 10745,73 → 0 Mbit/s |
| TC22 lần 2 | FAIL | RTT 0,074 → 56,928 ms; mất gói 87 %; thông lượng 0 → 0 Mbit/s |
| TC25 lần 1 (`lan1_reproducibility/`) | FAIL | 1/3 chu kỳ đạt (TC16 47/56, 54/56, 56/56); dựng lab đến hội tụ 32,3 / 26,6 / 24,2 s |
| TC26 RAM (trong TC25 lần 1) | PASS | 219 MiB cho các container lab; máy ảo dùng 843 MiB |
| TC25 lần 2 (`lan2_reproducibility_treo/`) | không kết thúc | chu kỳ 1 dựng lab 23,9 s rồi máy ảo treo hẳn ở TC16 |
| TC26 offline, TC27, HINH_* | chưa chạy | |

`lan0_loi_script/` là lần chạy đầu bị lỗi script (thiếu `shift`), không test nào chạy được; chỉ giữ số deploy.

## Máy ảo đứng hình

`nhay_gio.log` ghi 12 lần, trùng lúc chạy TC21, TC22, TC25:

| Giờ UTC | Đứng | Đang chạy |
|---|---|---|
| 16:13:24 | 150,4 s | TC21 timer mặc định lần 1 |
| 16:23:22 | 214,6 s | TC22 lần 1 |
| 16:32:29 | 487,3 s | TC22 lần 2 (soft lockup 455 s ở iperf3) |
| 16:39:47 | 419,5 s | TC22 lần 2 |
| 16:40:50, 16:41:25 | 5,3 s; 11,2 s | TC25 lần 1 |
| 16:44:37 | 160,5 s | TC25 lần 1 |
| 16:51:10 | 375,5 s | TC25 lần 1 |
| 16:59:54 | 523,6 s | TC25 lần 1 (soft lockup 487 s) |
| 17:08:39, 17:08:49 | 324,7 s; 10,2 s | TC25 lần 1 |
| 17:13:31 | 58,1 s | TC25 lần 2 |

Từ khoảng 17:12 UTC máy ảo treo hẳn. Kernel báo soft lockup trên cả 4 CPU, kéo dài 21370 s; đoạn kernel log được lưu ở
`lan2_reproducibility_treo/rcu_treo_vm.txt`. Máy ảo bị tắt cưỡng bức lúc 23:36 UTC rồi khởi động lại (42,9 s). Sau đó
chạy tiếp được bước deploy (27,8 s, hội tụ 28,6 s) thì dừng theo yêu cầu.

Kết luận: số TC21 timer mặc định, TC22 và TC25 bị nhiễu bởi các lần đứng hình, không dùng được làm số đo chính thức.
TC20 và TC21 timer 1/4 chạy trước lần đứng hình đầu tiên hoặc giữa các lần đứng.
