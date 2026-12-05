# Protocolo USB del IQOS ILUMA (solo lectura)

Comprobado en un IQOS ILUMA ONE (USB `2759:0003`, firmware con registros de historial de las versiones `0x0b` y `0x10`).

## Transporte

- HID de fabricante (usage page `0xFF00`).
- **Report `0x3F`**, 63 bytes: `<len> <trama sin el 00 inicial>` y ceros hasta el final.
- **Report `0x40`**, para respuestas largas: `<len+1> <seq> <datos>`. El bit 7 de `seq` marca el primer trozo, y `seq & 0x7f == 0` marca el último. Hay que juntar los trozos en orden.
- Un informe `3F 01 00` es de reposo y se ignora.

## Tramas

- **Clásica:** `net cab reg crc8`, con `crc8` = CRC-8 (polinomio 0x07, valor inicial 0) sobre `cab reg`.
  - `net`: `C0` aparato, `C9` segundo procesador.
  - Bits de la cabecera: `0x80` respuesta, `0x40` **escritura (nunca se envía)**, `0x20` error, `0x10` extendida.
- **Extendida:** `C0 10 <cuerpo…> crc16`, con CRC-16 (polinomio 0x755B, valor inicial 0) sobre el cuerpo, en little-endian.

## Lecturas usadas

Los desplazamientos van sobre la respuesta reensamblada `[net, cab, reg, datos…, crc]`.

| Qué | Envío | Respuesta |
|---|---|---|
| Número de serie | `C0 00 03 09` | ASCII en `datos` |
| Firmware | `C0 00 00 00` | bruto |
| Contadores | `C9 02 21 CD` | u32 en @0: calentamientos totales · u32 en @6: contador de uso (unos 2,35 por segundo) · u32 en @10: caladas totales |
| Estado | `C0 01 60 32` | `datos[2]` ≈ % de batería · `datos[3]` ≈ °C (aproximado) |
| Cargando | `C0 01 20 F5` | `datos[0] == 1` |
| Metadatos del historial | `C0 10 02 01 01 75 D6` | número de registros = u24 en `resp[9..11]` |
| Registro *i* | `C0 10 07 01 02 00 01 <i u24 LE> <crc16>` | ver abajo |

## Registro del historial (`resp` reensamblada, empieza por `C0 90 LL`)

- `resp[7..9]` = índice. `resp[11]` = versión del registro. Longitud total = `LL + 5`.
- **v0x0b:** hora (u32, segundos desde 2010-01-01 UTC) en `resp[13]`. N caladas = `(LL − 69) / 2`. Las caladas van justo antes de la CRC-16.
- **v0x10:** hora en `resp[17]`. N = `(LL − 110) / 2`. Las caladas van antes de 5 bytes + CRC-16.
- El byte anterior a las caladas vale N.
- Cada calada son 2 bytes, y el primero es el tiempo desde el inicio en unidades de 2 s.

Comprobado: la suma de caladas del historial coincide con el contador total del aparato con un error del 0,015 %.
