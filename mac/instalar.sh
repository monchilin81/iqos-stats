#!/bin/sh
# Instala la actualización automática en macOS: cada vez que enchufas un IQOS, lee las sesiones nuevas
# (solo lectura) y regenera ~/Library/Application Support/IQOS-Estadisticas/datos/dashboard.html
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
A="$HOME/Library/Application Support/IQOS-Estadisticas"
mkdir -p "$A/bin" "$A/herramientas" "$A/datos"
cp "$DIR/parsear.py" "$DIR/dashboard.py" "$DIR/iqos-sync.swift" "$A/herramientas/"
cp "$DIR/../index.html" "$A/herramientas/app.html"
swiftc -O "$A/herramientas/iqos-sync.swift" -o "$A/bin/iqos-sync"
[ -f "$A/datos/config.json" ] || printf '{"tereas_caja": 20, "precios": []}\n' > "$A/datos/config.json"
PL="$HOME/Library/LaunchAgents/local.iqos-estadisticas.plist"
cat > "$PL" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.iqos-estadisticas</string>
  <key>ProgramArguments</key><array><string>$A/bin/iqos-sync</string><string>--vigilar</string><string>$A/datos</string><string>$A/herramientas</string></array>
  <key>RunAtLoad</key><true/><key>KeepAlive</key><true/><key>ThrottleInterval</key><integer>60</integer>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$A/datos/registro.log</string><key>StandardErrorPath</key><string>$A/datos/registro.log</string>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/local.iqos-estadisticas" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PL"
echo "Listo. Enchufa tu IQOS y abre: $A/datos/dashboard.html"
