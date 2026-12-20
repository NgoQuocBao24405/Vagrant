@echo off
rem capture_traffic_wireshark.cmd - mo Wireshark tren Windows, xem goi tin THAT dang chay tren 1 day trong lab.
rem Cach dung (CMD hoac PowerShell, trong thu muc repo, vd D:\DACN_2380600151_NgoQuocBao\02_MaNguon_Vagrant):
rem    scripts\capture_traffic_wireshark.cmd                       -> mac dinh: router_chi_nhanh eth1 (day_tru_so_chi_nhanh)
rem    scripts\capture_traffic_wireshark.cmd router_bien eth3      -> chon router va cong khac
rem Can: Wireshark da cai (winget install WiresharkFoundation.Wireshark), lab dang chay.
setlocal
set NODE=%1
set IFACE=%2
if "%NODE%"=="" set NODE=router_chi_nhanh
if "%IFACE%"=="" set IFACE=eth1
set WS=C:\Program Files\Wireshark\Wireshark.exe
if not exist "%WS%" (
  echo Chua cai Wireshark. Cai bang lenh:  winget install WiresharkFoundation.Wireshark
  exit /b 1
)
echo Dang bat goi tin tren %NODE% %IFACE% ... (dong Wireshark de dung)
ssh may-ao-lab "sudo ip netns exec %NODE% tcpdump -U -n -i %IFACE% -w - 2>/dev/null" | "%WS%" -k -i -
