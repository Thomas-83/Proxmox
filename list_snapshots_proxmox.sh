#! /usr/bin/env bash

set -euo pipefail

python3 - "$@" <<'PY'
import subprocess, json, sys, datetime

def run_pvesh(path_parts):
    cmd = ["pvesh", "get"] + path_parts + ["--output-format", "json"]
    try:
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.PIPE)
    except subprocess.CalledProcessError:
        return None
    try:
        return json.loads(out)
    except Exception:
        return None

rows = []
nodes = run_pvesh(["/nodes"]) or []
for n in nodes:
    node = n.get("node")
    if not node:
        continue

    qemus = run_pvesh([f"/nodes/{node}/qemu"]) or []
    for vm in qemus:
        vmid = vm.get("vmid")
        if vmid is None:
            continue

        cfg = run_pvesh([f"/nodes/{node}/qemu/{vmid}/config"]) or {}
        vmname = cfg.get("name") or cfg.get("hostname") or "-"

        snaps = run_pvesh([f"/nodes/{node}/qemu/{vmid}/snapshot"]) or []
        if not snaps:
            continue

        for s in snaps:
            if s.get("name") == "current":
                continue

            sname = s.get("name", "-")
            desc = s.get("description", "-")
            st = s.get("snaptime")

            if st:
                try:
                    ts = int(st)
                    date = datetime.datetime.fromtimestamp(ts).strftime("%Y-%m-%d %H:%M:%S")
                except Exception:
                    ts = 0
                    date = "-"
            else:
                ts = 0
                date = "-"

            # on garde ts pour le tri
            rows.append([ts, node, str(vmid), vmname, date, sname, desc])

# === TRI PAR DATE CROISSANTE ===
rows.sort(key=lambda x: x[0])

if rows:
    headers = ["Node", "VMID", "VM Name", "Snapshot Date", "Snapshot Name", "Description"]
    table = [headers]

    for r in rows:
        table.append(r[1:])  # on enlève le timestamp interne

    # Largeur des colonnes
    col_widths = [max(len(str(row[i])) for row in table) for i in range(len(headers))]

    for idx, row in enumerate(table):
        line = " | ".join(str(row[i]).ljust(col_widths[i]) for i in range(len(headers)))
        print(line)
        if idx == 0:
            sep = "-+-".join("-" * col_widths[i] for i in range(len(headers)))
            print(sep)
else:
    print("Aucun snapshot trouvé sur le cluster.")
PY


