"""Convierte el volcado del archivo de sesiones del IQOS ILUMA ONE en un CSV.

Uso: python3 -I parsear.py <volcado.txt> <salida.csv>

Formato deducido el 2026-12-05 a partir de los datos de este aparato y de
nikopol666/iqos-monitor (docs/protocol.md). Trama reensamblada (sin el 00 inicial):
  d[0]=c0  d[1]=90  d[2]=LL  d[3:5]=01 02 (dirección)  d[5]=00  d[6]=01  d[7:10]=índice
  d[10]=LL-8  d[11]=versión del registro (0x0b antigua, 0x10 nueva)  d[12]=LL-8
  versión 0x0b: hora de inicio u32 en d[13:17]; base LL=69;  caladas antes de la CRC16 final
  versión 0x10: índice u32 en d[13:17], hora u32 en d[17:21]; base LL=110; caladas antes de 5 bytes + CRC16
  N caladas = (LL - base) / 2. Cada calada: 2 bytes, el primero = segundos desde el inicio / 2.
  Hora = segundos desde 2010-01-01 UTC.
"""
import csv
import sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

EPOCA = datetime(2010, 1, 1, tzinfo=timezone.utc)
MADRID = ZoneInfo("Europe/Madrid")
FORMATOS = {0x0B: (13, 69, 2), 0x10: (17, 110, 7)}  # versión: (pos. hora, LL base, bytes tras las caladas)


def parsear(linea):
    idx, hexa = linea.rstrip("\n").split("\t")
    if hexa == "ERROR":
        return {"indice": int(idx), "error": "sin respuesta"}
    d = bytes.fromhex(hexa)
    ll, ver = d[2], d[11]
    if ver not in FORMATOS or len(d) != ll + 5:
        return {"indice": int(idx), "error": f"formato desconocido v={ver:#x} len={len(d)} LL={ll}"}
    pos_hora, base, cola = FORMATOS[ver]
    n = (ll - base) // 2
    if (ll - base) % 2 or n < 0 or d[len(d) - cola - 2 * n - 1] != n:
        return {"indice": int(idx), "error": f"no cuadra el número de caladas (v={ver:#x} LL={ll})"}
    seg = int.from_bytes(d[pos_hora:pos_hora + 4], "little")
    caladas = d[len(d) - cola - 2 * n: len(d) - cola]
    tiempos = [caladas[2 * k] * 2 for k in range(n)]
    inicio = (EPOCA + timedelta(seconds=seg)).astimezone(MADRID) if seg else None
    return {
        "indice": int(idx),
        "inicio": inicio.strftime("%Y-%m-%d %H:%M:%S") if inicio else "",
        "caladas": n,
        "primera_calada_s": tiempos[0] if tiempos else "",
        "ultima_calada_s": tiempos[-1] if tiempos else "",
        "tiempos_caladas_s": " ".join(map(str, tiempos)),
        "version_registro": f"{ver:#04x}",
        "error": "",
        "_seg2010": seg,          # para dashboard.py (no va al CSV)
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
    print(f"{len(filas)} registros, {len(malos)} con error")
    for r in malos[:10]:
        print("  ", r)


if __name__ == "__main__":
    main()
