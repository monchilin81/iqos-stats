"""Turns a raw dump of the IQOS ILUMA session history into a CSV.

Usage: python3 -I parsear.py <dump.txt> <output.csv>

Format worked out on 2026-12-05 from an ILUMA ONE's own data and from
nikopol666/iqos-monitor (docs/protocol.md). Reassembled frame (without the leading 00):
  d[0]=c0  d[1]=90  d[2]=LL  d[3:5]=01 02 (address)  d[5]=00  d[6]=01  d[7:10]=index
  d[10]=LL-8  d[11]=record version (0x0b older, 0x10 newer)  d[12]=LL-8
  version 0x0b: start time u32 at d[13:17]; base LL=69;  puffs right before the final CRC16
  version 0x10: index u32 at d[13:17], time u32 at d[17:21]; base LL=110; puffs before 5 bytes + CRC16
  N puffs = (LL - base) / 2. Each puff: 2 bytes, the first = seconds since the start / 2.
  Time = seconds since 2010-01-01 UTC. Shown in the computer's local time zone.
"""
import csv
import sys
from datetime import datetime, timedelta, timezone

EPOCA = datetime(2010, 1, 1, tzinfo=timezone.utc)
FORMATOS = {0x0B: (13, 69, 2), 0x10: (17, 110, 7)}  # version: (time offset, base LL, bytes after the puffs)


def parsear(linea):
    idx, hexa = linea.rstrip("\n").split("\t")
    if hexa == "ERROR":
        return {"indice": int(idx), "error": "no response"}
    d = bytes.fromhex(hexa)
    ll, ver = d[2], d[11]
    if ver not in FORMATOS or len(d) != ll + 5:
        return {"indice": int(idx), "error": f"unknown format v={ver:#x} len={len(d)} LL={ll}"}
    pos_hora, base, cola = FORMATOS[ver]
    n = (ll - base) // 2
    if (ll - base) % 2 or n < 0 or d[len(d) - cola - 2 * n - 1] != n:
        return {"indice": int(idx), "error": f"puff count does not add up (v={ver:#x} LL={ll})"}
    seg = int.from_bytes(d[pos_hora:pos_hora + 4], "little")
    caladas = d[len(d) - cola - 2 * n: len(d) - cola]
    tiempos = [caladas[2 * k] * 2 for k in range(n)]
    inicio = (EPOCA + timedelta(seconds=seg)).astimezone() if seg else None
    return {
        "indice": int(idx),
        "inicio": inicio.strftime("%Y-%m-%d %H:%M:%S") if inicio else "",
        "caladas": n,
        "primera_calada_s": tiempos[0] if tiempos else "",
        "ultima_calada_s": tiempos[-1] if tiempos else "",
        "tiempos_caladas_s": " ".join(map(str, tiempos)),
        "version_registro": f"{ver:#04x}",
        "error": "",
        "_seg2010": seg,          # for dashboard.py (not written to the CSV)
        "_tiempos": tiempos,
    }


def main():
    filas = [parsear(l) for l in open(sys.argv[1], encoding="utf-8") if l.strip()]
    campos = ["indice", "inicio", "caladas", "primera_calada_s", "ultima_calada_s",
              "tiempos_caladas_s", "version_registro", "error"]
    with open(sys.argv[2], "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=campos)
        w.writeheader()
        for r in filas:
            w.writerow({k: r.get(k, "") for k in campos})
    malos = [r for r in filas if r.get("error")]
    print(f"{len(filas)} records, {len(malos)} with errors")
    for r in malos[:10]:
        print("  ", r)


if __name__ == "__main__":
    main()
