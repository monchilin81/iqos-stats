"""Builds the dashboard (and a combined CSV) for ALL the IQOS devices read into <data_dir>.

Usage: python3 -I dashboard.py <data_dir>
Reads:  archivo_<serial>.txt (raw history dump of each IQOS), estado_<serial>.json and config.json.
        If the old single-device archivo.txt/estado.json exist, they are renamed after their serial number.
Writes: dashboard.html (app.html with the data embedded) and sesiones.csv (every session, with an "iqos" column).
The app.html template is the same page as the public web version (index.html in the repo root).
File and field names stay in Spanish so existing installs keep working.
"""
import csv
import json
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
from parsear import EPOCA, parsear  # noqa: E402

D = Path(sys.argv[1])

# --- migration from the single-device version
if (D / "archivo.txt").exists() and (D / "estado.json").exists():
    serie = json.loads((D / "estado.json").read_text()).get("serie")
    if serie and not (D / f"archivo_{serie}.txt").exists():
        (D / "archivo.txt").rename(D / f"archivo_{serie}.txt")
        (D / "estado.json").rename(D / f"estado_{serie}.json")

config = json.loads((D / "config.json").read_text()) if (D / "config.json").exists() else {}
cfg = {"tereas_caja": int(config.get("sticks_paquete", config.get("tereas_caja", 20))),
       "precios": [{"desde": p["desde"], "precio_caja": float(p.get("precio_paquete", p.get("precio_caja", 0)))}
                   for p in config.get("precios", [])]}

aparatos, sesiones, filas_csv = [], [], []
for arch in sorted(D.glob("archivo_*.txt")):
    serie = arch.stem[len("archivo_"):]
    est_p = D / f"estado_{serie}.json"
    est = json.loads(est_p.read_text()) if est_p.exists() else {}
    bat = None
    if est.get("estado_60_bruto"):
        b = bytes.fromhex(est["estado_60_bruto"])
        bat = b[2] if len(b) >= 3 and b[2] <= 100 else None
    ultimo = -1
    ai = len(aparatos)
    for linea in arch.read_text(encoding="utf-8").splitlines():
        if not linea.strip():
            continue
        r = parsear(linea)
        if r.get("error"):
            continue
        ultimo = max(ultimo, r["indice"])
        seg, t = r["_seg2010"], r["_tiempos"]
        if not seg:
            continue
        unix = int(EPOCA.timestamp()) + seg
        n = r["caladas"]
        gap = (t[-1] - t[0]) / (n - 1) if n > 1 else 0
        sesiones.append([unix, n, t[-1] if t else 0, t[0] if t else None, round(gap, 1), ai])
        filas_csv.append([r["inicio"], n, r["ultima_calada_s"], r["primera_calada_s"], r["tiempos_caladas_s"], serie, r["indice"]])
    aparatos.append({"serie": serie, "modelo": est.get("modelo", "IQOS ILUMA"), "firmware": est.get("firmware_bruto"),
                     "caladas_total": est.get("caladas_total"), "calentamientos_total": est.get("calentamientos_total"),
                     "bateria": bat, "cargando": est.get("cargando"), "leido": est.get("leido"), "ultimo_indice": ultimo})

# Devices that only share their lifetime counter over USB (e.g. ILUMA i): no history file.
for est_p in sorted(D.glob("estado_*.json")):
    serie = est_p.stem[len("estado_"):]
    if (D / f"archivo_{serie}.txt").exists():
        continue
    est = json.loads(est_p.read_text())
    if est.get("sin_historial") and est.get("calentamientos_total") is not None:
        aparatos.append({"serie": serie, "modelo": est.get("modelo", "IQOS"), "firmware": est.get("firmware_bruto"),
                         "calentamientos_total": est["calentamientos_total"], "sin_historial": True,
                         "leido": est.get("leido"), "ultimo_indice": -1})

db = {"aparatos": aparatos, "sesiones": sesiones, "config": cfg}
datos = json.dumps(db, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
plantilla = (AQUI / "app.html").read_text(encoding="utf-8")
assert "/*DATOS*/" in plantilla
(D / "dashboard.html").write_text(plantilla.replace("/*DATOS*/", datos, 1), encoding="utf-8")

with open(D / "sesiones.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["inicio", "caladas", "ultima_calada_s", "primera_calada_s", "tiempos_caladas_s", "iqos", "indice"])
    w.writerows(sorted(filas_csv))
print(f"dashboard: {len(aparatos)} IQOS, {len(sesiones)} sesiones")
