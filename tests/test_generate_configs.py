"""test_generate_configs.py – TC28: kiểm thử bộ sinh cấu hình (scripts/generate_configs.py).

Dữ liệu mạng duy nhất nằm ở network/viqora.yml. Bộ sinh đọc file đó và tạo ra:
  configs/<router>/frr.conf, configs/may_chu_dns/db.viqora.lab, topology/viqora.clab.yml,
  docs/ip_address_plan.md, packet_tracer/configs/<thiết bị>.txt
Các kiểm thử ở đây KHÔNG cần lab đang chạy (chạy được trên Windows, trong VM và trong CI):
  python3 -m unittest tests/test_generate_configs.py -v
"""
import copy
import ipaddress
import os
import re
import subprocess
import sys
import unittest

import yaml

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import generate_configs as gen  # noqa: E402

DATA = os.path.join(ROOT, "network", "viqora.yml")


class TestModelHopLe(unittest.TestCase):
    """Dữ liệu mạng thật phải hợp lệ."""

    def setUp(self):
        self.model = gen.load(DATA)

    def test_du_lieu_that_khong_co_loi(self):
        self.assertEqual(gen.validate(self.model), [])

    def test_ten_thiet_bi_dung_dau_gach_duoi(self):
        for name in gen.all_nodes(self.model):
            self.assertNotIn("-", name, f"{name}: tên thiết bị phải dùng dấu _")

    def test_router_id_va_loopback_khong_trung(self):
        lo = [r["loopback"] for r in self.model["routers"].values()]
        self.assertEqual(len(lo), len(set(lo)))

    def test_moi_lien_ket_hai_dau_cung_mot_mang(self):
        for link in self.model["links"]:
            a = gen.endpoint_ip(self.model, link["a"])
            b = gen.endpoint_ip(self.model, link["b"])
            if a and b:
                self.assertEqual(a.network, b.network, link["name"])

    def test_vlan_tru_so_du_phong_ban_va_may_chu(self):
        names = {v["name"] for v in self.model["vlans"].values()}
        self.assertEqual(names, {"ke_toan", "kinh_doanh", "ky_thuat", "may_chu"})


class TestPhatHienLoi(unittest.TestCase):
    """Dữ liệu sai phải bị bắt trước khi dựng lab."""

    def setUp(self):
        self.model = gen.load(DATA)

    def test_trung_dia_chi_ip(self):
        m = copy.deepcopy(self.model)
        m["routers"]["router_chi_nhanh"]["interfaces"]["eth1"]["ip"] = "10.0.0.5/30"  # trùng router_tru_so eth2
        self.assertTrue(any("trùng IP" in e for e in gen.validate(m)))

    def test_lien_ket_toi_thiet_bi_khong_ton_tai(self):
        m = copy.deepcopy(self.model)
        m["links"].append({"name": "day_ma", "a": "router_tru_so:eth9", "b": "router_khong_co:eth1"})
        self.assertTrue(any("router_khong_co" in e for e in gen.validate(m)))

    def test_mot_cong_noi_hai_day(self):
        m = copy.deepcopy(self.model)
        m["links"].append({"name": "day_trung", "a": "router_tru_so:eth1", "b": "router_nha_mang_2:eth9"})
        self.assertTrue(any("router_tru_so:eth1" in e for e in gen.validate(m)))

    def test_hai_dau_khac_mang(self):
        m = copy.deepcopy(self.model)
        m["routers"]["router_chi_nhanh"]["interfaces"]["eth1"]["ip"] = "10.0.0.66/30"
        self.assertTrue(any("khác mạng" in e for e in gen.validate(m)))


class TestNoiDungSinhRa(unittest.TestCase):
    """Nội dung sinh ra phải đúng thiết kế."""

    @classmethod
    def setUpClass(cls):
        cls.model = gen.load(DATA)
        cls.out = gen.render_all(cls.model)

    def test_co_du_cac_tep(self):
        for r in self.model["routers"]:
            self.assertIn(f"configs/{r}/frr.conf", self.out)
            self.assertIn(f"packet_tracer/configs/{r}.txt", self.out)
        for f in ("topology/viqora.clab.yml", "configs/may_chu_dns/db.viqora.lab", "docs/ip_address_plan.md"):
            self.assertIn(f, self.out)

    def test_ospf_area2_la_stub_o_ca_hai_dau(self):
        for r in ("router_tru_so", "router_chi_nhanh_2"):
            self.assertIn(" area 0.0.0.2 stub", self.out[f"configs/{r}/frr.conf"].replace(" area 2 stub", " area 0.0.0.2 stub"))

    def test_nha_mang_du_phong_bang_floating_static(self):
        conf = self.out["configs/router_bien/frr.conf"]
        self.assertIn("ip route 0.0.0.0/0 203.0.113.1\n", conf)
        self.assertIn("ip route 0.0.0.0/0 203.0.113.5 250\n", conf)

    def test_subinterface_vlan_tren_router_tru_so(self):
        conf = self.out["configs/router_tru_so/frr.conf"]
        for vid, net in ((10, "192.168.10.1/24"), (11, "192.168.11.1/24"), (12, "192.168.12.1/24"), (20, "192.168.20.1/24")):
            self.assertIn(f"interface eth3.{vid}\n", conf)
            self.assertIn(f" ip address {net}\n", conf)

    def test_zone_dns_co_ten_moi_thiet_bi(self):
        zone = self.out["configs/may_chu_dns/db.viqora.lab"]
        for name in list(self.model["hosts"]) + list(self.model["routers"]):
            self.assertRegex(zone, rf"(?m)^{name}\s+IN A\s+")

    def test_packet_tracer_dung_cu_phap_cisco(self):
        ios = self.out["packet_tracer/configs/router_tru_so.txt"]
        self.assertIn("hostname router_tru_so", ios)
        self.assertIn("encapsulation dot1Q 10", ios)
        self.assertIn("area 2 stub", ios)
        bien = self.out["packet_tracer/configs/router_bien.txt"]
        self.assertIn("router bgp 65001", bien)
        self.assertIn("neighbor 203.0.113.5 remote-as 65002", bien)
        sw = self.out["packet_tracer/configs/switch_tru_so.txt"]
        self.assertIn("switchport mode trunk", sw)
        self.assertIn("switchport access vlan 11", sw)


class TestMoHinhPacketTracer(unittest.TestCase):
    """TC34: cấu hình Packet Tracer khớp thiết kế vật lý (cổng có thật trên 2911/2960) và chuẩn vận hành."""

    @classmethod
    def setUpClass(cls):
        cls.model = gen.load(DATA)
        cls.out = gen.render_all(cls.model)

    def test_khong_dung_cong_khong_ton_tai_tren_2911(self):
        # 2911 chỉ có Gi0/0–0/2 trên bo mạch; cổng thêm phải qua HWIC-1GE-SFP (Gi0/x/0)
        for r in self.model["routers"]:
            ios = self.out[f"packet_tracer/configs/{r}.txt"]
            self.assertNotRegex(ios, r"(?m)^interface GigabitEthernet[12]/0$", r)

    def test_vlan_may_chu_tren_router_tru_so(self):
        ios = self.out["packet_tracer/configs/router_tru_so.txt"]
        self.assertIn("interface GigabitEthernet0/2.20\n", ios)
        self.assertIn(" encapsulation dot1Q 20\n ip address 192.168.20.1 255.255.255.0", ios)
        self.assertIn("passive-interface GigabitEthernet0/2.20", ios)

    def test_cong_quang_sfp_cho_chi_nhanh_2_va_nha_mang_2(self):
        tru_so = self.out["packet_tracer/configs/router_tru_so.txt"]
        self.assertIn("interface GigabitEthernet0/0/0\n description day_tru_so_chi_nhanh_2", tru_so)
        cn2 = self.out["packet_tracer/configs/router_chi_nhanh_2.txt"]
        self.assertIn("interface GigabitEthernet0/0/0\n description day_tru_so_chi_nhanh_2", cn2)
        bien = self.out["packet_tracer/configs/router_bien.txt"]
        self.assertIn("interface GigabitEthernet0/0/0\n description day_bien_nha_mang_2", bien)
        nm2 = self.out["packet_tracer/configs/router_nha_mang_2.txt"]
        self.assertIn("interface GigabitEthernet0/0/0\n description day_bien_nha_mang_2", nm2)

    def test_switch_tru_so_trunk_mang_ca_vlan_may_chu(self):
        sw = self.out["packet_tracer/configs/switch_tru_so.txt"]
        self.assertIn("switchport trunk allowed vlan 10,11,12,20", sw)
        self.assertIn("switchport trunk native vlan 999", sw)
        self.assertIn("spanning-tree portfast", sw)

    def test_switch_may_chu_co_cau_hinh(self):
        sw = self.out["packet_tracer/configs/switch_may_chu.txt"]
        self.assertIn("hostname switch_may_chu", sw)
        self.assertEqual(sw.count("switchport access vlan 20"), 2)

    def test_access_vlan_khop_vlan_cua_may(self):
        # VLAN của cổng access phải đúng mạng của máy cắm vào cổng đó (lab và Packet Tracer dùng chung khai báo)
        nets = {vid: ipaddress.ip_network(v["subnet"]) for vid, v in self.model["vlans"].items()}
        for link in self.model["links"]:
            sw, port = link["a"].split(":")
            host = link["b"].split(":")[0]
            if sw in self.model["switches"] and host in self.model["hosts"]:
                ip = ipaddress.ip_interface(self.model["hosts"][host]["ip"]).ip
                self.assertIn(ip, nets[self.model["switches"][sw]["ports"][port]["access"]], link["name"])

    def test_chuan_bao_mat_co_ban(self):
        for name in list(self.model["routers"]) + list(self.model["switches"]):
            ios = self.out[f"packet_tracer/configs/{name}.txt"]
            for cmd in ("service password-encryption", "ip domain-name viqora.lab", "ip ssh version 2",
                        " transport input ssh", "banner motd"):
                self.assertIn(cmd, ios, f"{name}: thiếu {cmd!r}")


class TestLabKhopPacketTracer(unittest.TestCase):
    """TC34: lab ContainerLab và mô hình Packet Tracer là cùng một mạng (so hai đầu ra đã sinh, không so dữ liệu nguồn)."""

    @classmethod
    def setUpClass(cls):
        cls.model = gen.load(DATA)
        cls.out = gen.render_all(cls.model)
        cls.clab = yaml.safe_load(cls.out["topology/viqora.clab.yml"])["topology"]
        cls.pif = cls.model["packet_tracer"]["interfaces"]

    def _ios(self, node):
        """Cấu hình IOS -> {cổng: [các dòng lệnh]}."""
        khoi, cong = {}, None
        for dong in self.out[f"packet_tracer/configs/{node}.txt"].splitlines():
            if dong.startswith("interface "):
                cong = dong.split(" ", 1)[1]
                khoi[cong] = []
            elif dong.startswith(" ") and cong:
                khoi[cong].append(dong.strip())
            else:
                cong = None
        return khoi

    def _cisco(self, node, port):
        goc, _, vlan = port.partition(".")
        return self.pif[node][goc] + (f".{vlan}" if vlan else "")

    def test_cung_danh_sach_thiet_bi(self):
        nodes = set(self.clab["nodes"])
        self.assertEqual(nodes, set(gen.all_nodes(self.model)))
        ios = {os.path.basename(f)[:-4] for f in self.out if f.startswith("packet_tracer/configs/")}
        self.assertEqual(ios, nodes - set(self.model["hosts"]))
        self.assertFalse([n for n, d in self.clab["nodes"].items() if d.get("kind") == "bridge"])

    def test_moi_dau_day_cua_lab_co_cong_cisco_rieng(self):
        da_dung = set()
        for link in self.clab["links"]:
            for dau in link["endpoints"]:
                node, port = dau.split(":")
                if node in self.model["hosts"]:
                    continue
                cong = self._cisco(node, port)
                self.assertIn(cong, self._ios(node), dau)
                self.assertNotIn((node, cong), da_dung, dau)
                da_dung.add((node, cong))
        self.assertEqual(da_dung, {(n, c) for n, d in self.pif.items() for c in d.values()})

    def test_cung_dia_chi_ip_va_cost(self):
        for r in self.model["routers"]:
            ios = self._ios(r)
            khoi = re.findall(r"(?ms)^interface (eth\S+)\n(.*?)^exit$", self.out[f"configs/{r}/frr.conf"])
            self.assertTrue(khoi)
            for port, noi_dung in khoi:
                lenh = ios[self._cisco(r, port)]
                ip = re.search(r"(?m)^ ip address (\S+)$", noi_dung)
                ky_vong = []
                if ip:
                    i = ipaddress.ip_interface(ip.group(1))
                    ky_vong = [f"ip address {i.ip} {i.netmask}"]
                self.assertEqual([x for x in lenh if x.startswith("ip address")], ky_vong, f"{r} {port}")
                cost = re.findall(r"(?m)^ (ip ospf cost \d+)$", noi_dung)
                self.assertEqual([x for x in lenh if x.startswith("ip ospf cost")], cost, f"{r} {port}")

    def test_cung_vlan_tren_tung_cong_switch(self):
        for s in self.model["switches"]:
            lab = {}
            for lenh in self.clab["nodes"][s]["exec"]:
                g = re.match(r"bridge vlan add dev (\S+) vid (\d+)( pvid untagged)?$", lenh)
                if g:
                    lab.setdefault(self._cisco(s, g.group(1)), set()).add((int(g.group(2)), bool(g.group(3))))
            pt = {}
            for cong, lenh in self._ios(s).items():
                if cong.startswith("range"):
                    continue
                for x in lenh:
                    if x.startswith("switchport access vlan "):
                        pt[cong] = {(int(x.split()[-1]), True)}
                    elif x.startswith("switchport trunk allowed vlan "):
                        pt[cong] = {(int(v), False) for v in x.split()[-1].split(",")}
            self.assertEqual(lab, pt, s)

    def test_cung_bgp_va_tuyen_tinh(self):
        """FRR và IOS phải cùng láng giềng, cùng mạng quảng bá, cùng tuyến tĩnh (kể cả khoảng cách quản trị)."""
        for r in self.model["routers"]:
            frr = self.out[f"configs/{r}/frr.conf"]
            ios = self.out[f"packet_tracer/configs/{r}.txt"]
            lang_gieng = r"(?m)^ neighbor (\S+) remote-as (\d+)$"
            self.assertEqual(re.findall(lang_gieng, frr), re.findall(lang_gieng, ios), r)
            self.assertEqual(re.findall(r"(?m)^router bgp \d+$", frr), re.findall(r"(?m)^router bgp \d+$", ios), r)
            mang_frr = re.findall(r"(?m)^  network (\S+)$", frr)
            mang_ios = [str(ipaddress.ip_network(f"{a}/{b}"))
                        for a, b in re.findall(r"(?m)^ network (\S+) mask (\S+)$", ios)]
            self.assertEqual(mang_frr, mang_ios, r)
            tinh_frr = {(p, v, int(d or 1)) for p, v, d in re.findall(r"(?m)^ip route (\S+) (\S+)(?: (\d+))?$", frr)}
            tinh_ios = {(str(ipaddress.ip_network(f"{a}/{b}")), v, int(d or 1))
                        for a, b, v, d in re.findall(r"(?m)^ip route (\S+) (\S+) (\S+)(?: (\d+))?$", ios)}
            self.assertEqual(tinh_frr, tinh_ios, r)
            self.assertEqual("default-information originate" in frr, "default-information originate" in ios, r)

    def test_cung_vung_ospf(self):
        for r in self.model["routers"]:
            frr = re.findall(r"(?m)^ network (\S+) area (\d+)$", self.out[f"configs/{r}/frr.conf"])
            ios = []
            for a, w, v in re.findall(r"(?m)^ network (\S+) (\S+) area (\d+)$", self.out[f"packet_tracer/configs/{r}.txt"]):
                dai = 32 - int(ipaddress.ip_address(w)).bit_length()
                ios.append((f"{a}/{dai}", v))
            self.assertEqual(frr, ios, r)

    def test_khong_nen_tang_nao_dung_chinh_sach_rieng(self):
        # Packet Tracer không có route-map/prefix-list trong BGP nên lab cũng không dùng
        for f, noi_dung in self.out.items():
            if f.endswith("frr.conf") or f.startswith("packet_tracer/"):
                self.assertNotRegex(noi_dung, r"(?m)^\s*(ip prefix-list|route-map|neighbor \S+ (route-map|default-originate))", f)

    def test_mo_ta_cong_ghi_dung_ten_cong_cua_nen_tang(self):
        for n in self.pif:
            self.assertNotRegex(self.out[f"packet_tracer/configs/{n}.txt"], r"description .*\beth\d", n)
        self.assertIn("description day_tru_so_bien toi router_bien Gi0/0", self.out["packet_tracer/configs/router_tru_so.txt"])
        self.assertIn("description day_tru_so_bien toi router_bien eth1", self.out["configs/router_tru_so/frr.conf"])

    def test_phat_hien_trunk_hai_dau_lech_vlan(self):
        m = copy.deepcopy(self.model)
        m["switches"]["switch_may_chu"]["ports"]["eth1"]["trunk"] = [30]
        self.assertTrue(any("day_switch_may_chu" in e for e in gen.validate(m)))

    def test_phat_hien_thieu_anh_xa_cong_cisco(self):
        m = copy.deepcopy(self.model)
        del m["packet_tracer"]["interfaces"]["switch_tru_so"]["eth5"]
        self.assertTrue(any("switch_tru_so:eth5" in e for e in gen.validate(m)))


class TestKhongLechVoiRepo(unittest.TestCase):
    """Tệp trong repo phải đúng bằng tệp sinh ra (ai sửa tay sẽ bị phát hiện)."""

    def test_check_khong_lech(self):
        r = subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "generate_configs.py"), "--check"],
                           cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
