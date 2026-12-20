#!/usr/bin/env python3
"""generate_configs.py – sinh toàn bộ cấu hình mạng Viqora từ một file dữ liệu duy nhất.

Đầu vào : network/viqora.yml (thiết bị, cổng, địa chỉ IP, OSPF, BGP, VLAN, DNS)
Mẫu     : templates/*.j2 (Jinja2)
Đầu ra  : configs/<router>/frr.conf, configs/may_chu_dns/db.viqora.lab, topology/viqora.clab.yml,
          packet_tracer/configs/<thiết bị>.txt, docs/ip_address_plan.md

Cách dùng (trên Windows hoặc trong máy ảo, ở thư mục gốc repo):
  python3 scripts/generate_configs.py           kiểm tra dữ liệu rồi ghi các file
  python3 scripts/generate_configs.py --check   chỉ so sánh, file nào lệch thì báo và trả mã 1
Dữ liệu sai (trùng IP, dây nối tới thiết bị không có, hai đầu dây khác mạng…) bị từ chối, không file nào được ghi.
"""
import argparse
import ipaddress
import os
import sys

import jinja2
import yaml

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_DATA = os.path.join(ROOT, "network", "viqora.yml")
TEMPLATES = os.path.join(ROOT, "templates")


# ---------------------------------------------------------------- đọc và kiểm tra dữ liệu
def load(path=DEFAULT_DATA):
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


def all_nodes(m):
    return {**m["routers"], **m["switches"], **m["hosts"]}


def _ports(m, node):
    """Các cổng (tên -> dict) của một thiết bị."""
    if node in m["routers"]:
        return m["routers"][node]["interfaces"]
    if node in m["switches"]:
        return m["switches"][node].get("ports", {})
    if node in m["hosts"]:
        return {"eth1": m["hosts"][node]}
    return None


def endpoint_ip(m, ep):
    node, port = ep.split(":")
    ports = _ports(m, node) or {}
    ip = (ports.get(port) or {}).get("ip")
    return ipaddress.ip_interface(ip) if ip else None


def validate(m):
    errors = []
    nodes = all_nodes(m)
    # 1) địa chỉ IP không trùng (cổng router, máy, loopback)
    seen = {}
    def add_ip(ip, where):
        addr = str(ipaddress.ip_interface(ip).ip)
        if addr in seen:
            errors.append(f"trùng IP {addr}: {seen[addr]} và {where}")
        seen[addr] = where
    for r, d in m["routers"].items():
        add_ip(d["loopback"], f"{r}:lo")
        for i, p in d["interfaces"].items():
            if p.get("ip"):
                add_ip(p["ip"], f"{r}:{i}")
    for h, d in m["hosts"].items():
        add_ip(d["ip"], f"{h}:eth1")
    # 2) dây nối: thiết bị tồn tại, mỗi cổng chỉ một dây, hai đầu cùng mạng
    used = {}
    for link in m["links"]:
        for side in ("a", "b"):
            ep = link[side]
            node = ep.split(":")[0]
            if node not in nodes:
                errors.append(f"{link['name']}: thiết bị {node} không tồn tại")
                continue
            if ep in used:
                errors.append(f"{link['name']}: cổng {ep} đã nối với dây {used[ep]}")
            used[ep] = link["name"]
        try:
            a, b = endpoint_ip(m, link["a"]), endpoint_ip(m, link["b"])
        except (AttributeError, ValueError):
            continue
        if a and b and a.network != b.network:
            errors.append(f"{link['name']}: hai đầu khác mạng ({a} và {b})")
    # 3) gateway của máy phải nằm trong mạng của máy
    for h, d in m["hosts"].items():
        if ipaddress.ip_address(d["gw"]) not in ipaddress.ip_interface(d["ip"]).network:
            errors.append(f"{h}: gateway {d['gw']} khác mạng {d['ip']}")
    # 4) router-id (loopback) không trùng
    los = [d["loopback"] for d in m["routers"].values()]
    if len(los) != len(set(los)):
        errors.append("trùng loopback/router-id giữa các router")
    return errors


# ---------------------------------------------------------------- tính dữ liệu dẫn xuất cho mẫu
def _plist(permit, m):
    if permit == "company":
        return list(m["company_prefixes"])
    if permit == "any":
        return ["0.0.0.0/0 le 32"]
    return list(permit)


def _area(a):
    return str(ipaddress.ip_address(int(a)))


def router_view(m, name):
    r = m["routers"][name]
    v = {"name": name, **r}
    ifaces = []
    for ifname, p in r["interfaces"].items():
        ifaces.append({"name": ifname, **p})
    # FRR sắp cổng theo tên: eth1, eth2, eth3, eth3.10…, lo
    v["iface_list"] = sorted(ifaces, key=lambda i: [int(x) if x.isdigit() else x
                                                     for x in i["name"].replace("eth", "").split(".")])
    ospf_nets = []
    if r.get("ospf") is not None or any("area" in p for p in r["interfaces"].values()):
        o = r.get("ospf", {})
        for p in v["iface_list"]:
            if "area" in p:
                ospf_nets.append((str(ipaddress.ip_interface(p["ip"]).network), p["area"]))
        ospf_nets.append((f"{r['loopback']}/32", o.get("loopback_area", 0)))
        # FRR in lệnh network theo thứ tự địa chỉ tăng dần: sắp giống hệt để so được với cấu hình đang chạy
        v["ospf_networks"] = sorted(ospf_nets, key=lambda x: ipaddress.ip_network(x[0]))
        v["stub_areas"] = o.get("stub_areas", [])
        v["default_originate"] = o.get("default_originate", False)
        v["ospf_areas"] = sorted({a for _, a in ospf_nets})
    else:
        v["ospf_networks"] = []
    bgp = r.get("bgp")
    if bgp:
        nets = bgp.get("networks", [])
        b = {"asn": bgp["asn"], "networks": _plist(nets, m) if nets else [], "neighbors": []}
        plists, rmaps = [], []
        for n in bgp["neighbors"]:
            nb = dict(n)
            for direction in ("import", "export"):
                pol = n.get(direction, {})
                tag = "IN" if direction == "import" else "OUT"
                pl_name = f"PL_{n['name']}_{tag}"
                rm_name = f"RM_{n['name']}_{tag}"
                plists.append({"name": pl_name, "entries": _plist(pol.get("permit", []), m)})
                rmaps.append({"name": rm_name, "plist": pl_name,
                              "local_pref": pol.get("local_pref"),
                              "prepend": " ".join([str(bgp["asn"])] * pol.get("prepend", 0))})
                nb[f"rm_{tag.lower()}"] = rm_name
            b["neighbors"].append(nb)
        v["bgp"] = b
        v["prefix_lists"] = plists
        v["route_maps"] = sorted(rmaps, key=lambda x: x["name"])
        v["prefix_lists"] = sorted(plists, key=lambda x: x["name"])
    else:
        v["bgp"] = None
        v["prefix_lists"], v["route_maps"] = [], []
    return v


def _cisco_mask(cidr):
    i = ipaddress.ip_interface(cidr)
    return f"{i.ip} {i.netmask}"


def _wildcard(cidr):
    n = ipaddress.ip_network(cidr, strict=False)
    return f"{n.network_address} {n.hostmask}"


def _cisco_prefix(entry):
    return entry


def render_all(m):
    env = jinja2.Environment(loader=jinja2.FileSystemLoader(TEMPLATES), keep_trailing_newline=True,
                             trim_blocks=True, lstrip_blocks=True, undefined=jinja2.StrictUndefined)
    env.filters.update(area=_area, mask=_cisco_mask, wildcard=_wildcard,
                       network=lambda c: str(ipaddress.ip_interface(c).network),
                       addr=lambda c: str(ipaddress.ip_interface(c).ip),
                       netmask=lambda c: str(ipaddress.ip_interface(c).netmask))
    out = {}
    pt_if = m.get("packet_tracer", {}).get("interfaces", {})
    routers = {r: router_view(m, r) for r in m["routers"]}
    for r, v in routers.items():
        out[f"configs/{r}/frr.conf"] = env.get_template("frr.conf.j2").render(r=v, m=m)
        out[f"packet_tracer/configs/{r}.txt"] = env.get_template("ios_router.j2").render(
            r=v, m=m, pif=pt_if.get(r, {}))
    for s, d in m["switches"].items():
        if d.get("kind") == "vlan":
            out[f"packet_tracer/configs/{s}.txt"] = env.get_template("ios_switch.j2").render(
                s={"name": s, **d}, m=m, pif=pt_if.get(s, {}))
    records = []
    for h, d in m["hosts"].items():
        records.append((h, "A", str(ipaddress.ip_interface(d["ip"]).ip)))
    for r, d in m["routers"].items():
        records.append((r, "A", d["loopback"]))
    out[f"configs/may_chu_dns/db.{m['company']['domain']}"] = env.get_template("zone.j2").render(
        m=m, records=records)
    out[f"topology/{m['company']['lab']}.clab.yml"] = env.get_template("clab.yml.j2").render(
        m=m, routers=routers)
    out["docs/ip_address_plan.md"] = env.get_template("ip_address_plan.md.j2").render(
        m=m, routers=routers, pt_if=pt_if)
    return out


# ---------------------------------------------------------------- dòng lệnh
def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--data", default=DEFAULT_DATA)
    ap.add_argument("--check", action="store_true", help="chỉ kiểm tra file trong repo có khớp dữ liệu không")
    a = ap.parse_args(argv)
    m = load(a.data)
    errs = validate(m)
    if errs:
        print("DU LIEU SAI – khong sinh cau hinh:")
        for e in errs:
            print("  -", e)
        return 2
    out = render_all(m)
    lech = []
    for rel, content in sorted(out.items()):
        path = os.path.join(ROOT, rel)
        old = open(path, encoding="utf-8").read() if os.path.exists(path) else None
        if old == content:
            continue
        lech.append(rel)
        if not a.check:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(content)
    if a.check:
        if lech:
            print("LECH so voi network/viqora.yml (chay: python3 scripts/generate_configs.py):")
            for rel in lech:
                print("  -", rel)
            return 1
        print(f"KHOP: {len(out)} file dung bang du lieu network/viqora.yml")
        return 0
    print(f"Da sinh {len(out)} file, {len(lech)} file thay doi" + (":" if lech else "."))
    for rel in lech:
        print("  -", rel)
    return 0


if __name__ == "__main__":
    sys.exit(main())
