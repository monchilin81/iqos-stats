# Mis tereas: estadísticas de tu IQOS ILUMA

[English](README.md) · **Español**

Conecta tu IQOS ILUMA al ordenador con su cable USB-C y descubre cuánto fumas de verdad. El aparato guarda internamente el historial de cada terea: cuándo empezó, cuántas caladas diste y en qué segundo diste cada una. Esta página lo lee y te lo enseña.

**👉 Úsalo aquí:** https://monchilin81.github.io/iqos-stats/ (Chrome o Edge en un ordenador)

## Qué verás

- Tereas al día, a la semana y al mes, con filtro de fechas.
- **Dinero gastado**: en total, por mes y por año, y lo que gastarías al año a tu ritmo actual. Tú pones el precio de la caja.
- **Tus hábitos**:
  - a qué hora fumas y qué días de la semana más
  - la hora de tu primera y tu última terea del día
  - cuántas encadenas
  - caladas por terea y cada cuánto das una calada
- Un calendario del último año, día a día.
- **Wrapped**: tu año en tereas en pantallas tipo historias, con equivalentes («eso son X cafés…») y una imagen para compartir.
- Varios IQOS juntos: conecta uno detrás de otro y se suman.
- Descarga de tus datos en CSV.
- En español o en inglés: sale en el idioma de tu navegador y se cambia con el botón ES/EN.

## Privacidad y seguridad

- **Todo pasa en tu navegador.** No hay servidor: los datos se guardan solo en tu ordenador (localStorage).
- **Solo lectura.** La página únicamente envía consultas de lectura. El código bloquea cualquier orden de escritura, así que no puede cambiar ajustes, bloquear el aparato ni tocar el firmware.

## Cómo se usa

1. Abre la página en **Chrome o Edge** en un ordenador. Safari y Firefox no tienen WebHID.
2. Enchufa el IQOS con el cable USB-C.
3. Pulsa **Conectar IQOS** y elígelo en la lista.
4. Espera a que lea el historial. Unas 7.000 sesiones tardan unos 15 minutos la primera vez. Las siguientes veces solo lee las nuevas.

## Modelos

- **IQOS ILUMA ONE**: probado, con historial completo.
- **IQOS ILUMA i** (aparece como «THS 3.0 - IQOS 4.0I»): probado. Por USB solo da el total de tereas de por vida, no el historial por sesiones, así que sale en una tarjeta aparte «sin historial». Si dice que no responde, seguramente está en reposo: desenchúfalo, pulsa el botón y vuelve a enchufarlo.
- ILUMA e ILUMA PRIME usan el mismo protocolo según otros proyectos, pero no lo he podido comprobar.

Si lo pruebas con otro modelo, abre un issue y cuéntame qué tal.

## Extra para macOS: que se actualice solo al enchufarlo

La carpeta `mac/` instala un pequeño programa que, cada vez que enchufas un IQOS al Mac, lee lo nuevo y regenera tu dashboard en `~/Library/Application Support/IQOS-Estadisticas/datos/dashboard.html`. Hace falta tener las Command Line Tools de Xcode.

```sh
sh mac/install.sh
```

## Cómo funciona

El IQOS ILUMA aparece por USB como un dispositivo HID. Las consultas viajan en el informe `0x3F`: `3F <longitud> <trama>`. Las respuestas largas llegan troceadas en el informe `0x40`. Hay dos tipos de trama:

- **Clásica:** `red cabecera registro CRC8`.
- **Extendida:** del historial, con CRC-16.

Los detalles están en [`PROTOCOL.md`](PROTOCOL.md) (en inglés).

## Créditos

El protocolo lo documentaron antes otras personas, y este proyecto se basa en su trabajo:

- [nikopol666/iqos-monitor](https://github.com/nikopol666/iqos-monitor) (MIT): registros, historial y tiempos de las caladas.
- [tiritfurkan/iqos-bar](https://github.com/tiritfurkan/iqos-bar) (MIT): formato USB y contadores.
- [SabriEzzine/iqos-scope](https://github.com/SabriEzzine/iqos-scope): WebHID.
- [hauntedfail/iqos](https://github.com/hauntedfail/iqos): protocolo SCP por Bluetooth.

## Aviso

Proyecto personal y no oficial, sin relación con Philip Morris International. IQOS, ILUMA y TEREA son marcas de sus propietarios. Se usa bajo tu responsabilidad.
