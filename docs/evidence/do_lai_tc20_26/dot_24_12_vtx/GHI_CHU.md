# Kết quả đo các TC trên thiết kế hiện tại

Mã được đo: commit `579bb6f`. Lab Viqora gồm 16 node (7 router FRR, 2 switch Linux bridge, 7 máy trạm/máy chủ), chạy bằng containerlab 0.82.0 trong máy ảo `may-ao-lab` (4 vCPU, 6 GiB RAM).

Cách đo: script `../chay_do_vtx.sh` chạy từng test trong `tests/`. Mỗi lần chạy có một thư mục riêng `<test>_lanN/` gồm `chay.log`, `KET_QUA.txt` và các log/CSV mà test sinh ra. Một lần chạy chỉ được tính khi máy ảo không đứng hình trong suốt lần chạy đó (xem mục "Môi trường đo"). Mỗi test được chạy tối đa 3 lần, và chỉ lấy lần hợp lệ.

## Bảng tổng hợp

| TC / hạng mục | Kết quả | Số đo (lần hợp lệ) | Thư mục |
|---|---|---|---|
| Khởi động máy ảo từ trạng thái tắt (`vagrant up`) | đạt | 51,2 s (lần sau 50,5 s); chỉ tiêu ≤ 120 s | `vagrant_up_lanh_nem.txt` |
| Triển khai lab (`deploy_network.sh`) đến khi OSPF/BGP hội tụ | đạt | 27,4 s; 29,7 s; 28,0 s | `tong_hop_*.txt` |
| Smoke (`test_smoke.sh`, 15 mục) | PASS | 15/15 mục, 14 s | `smoke_lan2/`, `smoke_cuoi_lan1/` |
| TC01 – kiểm tra máy host (`host-check.ps1 -Mode vm`) | FAIL | HypervisorPresent = True, VBS đang chạy; các mục RAM, đĩa, VirtualBox 7.2, Vagrant 2.4.9, Git đều PASS | `TC01_host_check.log` |
| TC20 – rút dây, OSPF chuyển đường | PASS | gián đoạn 0,0 / 0,0 / 0,0 s (chỉ tiêu ≤ 2 s) | `link_failure_lan3/` |
| TC21 – lỗi im lặng, timer mặc định | PASS | gián đoạn 20,8 / 30,2 / 30,2 s (≤ 45 s) | `link_failure_lan3/` |
| TC21 – lỗi im lặng, timer 1/4 | PASS | gián đoạn 4,0 / 3,2 / 3,4 s (≤ 5 s) | `link_failure_lan3/` |
| TC22 – suy giảm liên kết bằng netem | PASS | RTT 0,077 → 54,338 ms; mất gói 4 %; thông lượng 10388,76 → 0,94 Mbit/s; RTT sau khi gỡ 0,080 ms | `link_degradation_lan3/` |
| TC25 – tái lập 3 chu kỳ destroy/deploy | không có lần hợp lệ | dựng lab đến hội tụ 22,9–27,6 s ở cả 9 chu kỳ; TC16 đạt 56/56 ở mọi chu kỳ không có đứng hình | `reproducibility_lan1..3/` |
| TC26 – RAM khi lab ổn định | PASS | 16 container lab dùng 225 MiB (chỉ tiêu ≤ 3072 MiB); máy ảo dùng 873 MiB | `ram_on_dinh.txt` |
| TC26 – triển khai offline (image từ tệp tar) | PASS | xuất image + dựng lab offline + smoke: 88 s | `offline_lan1/` |
| TC27 – bộ bằng chứng | FAIL | 30/32 TC có bằng chứng trong `docs/evidence/`; thiếu TC01, TC06 | `evidence_coverage_lan1/` |
| TC31 – hai nhà mạng, BGP | PASS | 2 phiên Established; đi Internet qua nhà mạng 1, floating static AD 250 qua nhà mạng 2 sẵn sàng | `isp_redundancy_lan1/` |
| TC32 – mất nhà mạng 1 | PASS | tự chuyển sang nhà mạng 2, gián đoạn 0,0 s; cắm lại thì quay về nhà mạng 1 | `isp_redundancy_lan1/` |

Tệp trạng thái dạng văn bản: `HINH_39_deploy.txt` (containerlab inspect + VLAN switch_may_chu), `HINH_311_ospf.txt` (OSPF router_chi_nhanh_2, router_chi_nhanh), `HINH_bgp.txt` (BGP router_bien), `HINH_vlan.txt` (VLAN switch_tru_so).

### TC25 chi tiết theo chu kỳ

| Lần | Chu kỳ 1 | Chu kỳ 2 | Chu kỳ 3 |
|---|---|---|---|
| 1 | TC16 52/56 (có đứng hình) | TC16 53/56 (có đứng hình) | 56/56 |
| 2 | 56/56 | TC16 52/56 (có đứng hình) | 56/56 |
| 3 | TC16 53/56 (có đứng hình) | 56/56 | 56/56 |

Cả 4 chu kỳ không đạt đều trùng lúc máy ảo đứng hình hơn 200 s. Cả 5 chu kỳ không có đứng hình lớn đều đạt 100 %. Vì lần nào cũng có ít nhất một chu kỳ bị đứng hình nên không có lần chạy TC25 nào hợp lệ.

## Môi trường đo

- Trên máy host vẫn còn Windows hypervisor (VBS do Windows Hello giữ), nên VirtualBox chạy qua Hyper-V (NEM), không dùng VT-x trực tiếp. `VBox.log` ghi: `HM: HMR3Init: Attempting fall back to NEM: VT-x is not available`. Các lần kiểm tra được lưu ở `BUOC0_VAN_CON_NEM.txt`.
- Trong lúc đo, bộ dò `../nhay.py` chạy liên tục trong máy ảo (ngưỡng 1,5 s) và ghi vào `nhay_gio_a.log`, `nhay_gio_a2.log`, `nhay_gio_b.log`.
  - Nhóm a có 4 lần đứng hình (406,8 s; 357,0 s; 33,9 s; 60,5 s), trùng với smoke lần 1 và TC20/21 lần 1–2.
  - Nhóm a2 (TC20/21 lần 3, TC26, TC27) không có lần đứng hình nào.
  - Nhóm b có 14 lần đứng hình, dài nhất 1840,9 s. Các lần dài đều rơi vào lúc chạy iperf3 có giới hạn băng thông (TC22) và lúc dựng/kiểm thử lặp lại (TC25).
- Có 3 lần máy ảo treo hẳn (SSH không trả lời), mình đã tắt cứng rồi khởi động lại: một lần lúc hoàn nguyên TC19 để chụp ảnh, một lần trong TC20/21 lần 2, và một lần kẹt ở initramfs khi khởi động lại. Log ở `vagrant_halt_sau_treo*.log`, `vagrant_up_sau_treo*.log`.
- Các lần chạy bị loại vì đứng hình vẫn được giữ lại: `smoke_lan1`, `link_failure_lan1`, `link_failure_lan2` (treo giữa chừng), `link_degradation_lan1`, `link_degradation_lan2`, `reproducibility_lan1..3`.
- Lần `vagrant up` ngay sau khi máy ảo treo mất 614,3 s. Số này không dùng làm số đo khởi động.
