// iqos-sync: reads an IQOS ILUMA over USB (READ-ONLY) and updates the data and the dashboard.
//
// Usage:
//   iqos-sync <data_dir> <tools_dir>            syncs once if a device is plugged in
//   iqos-sync --vigilar <data_dir> <tools_dir>  keeps running and syncs every time a device is plugged in
//
// Safety: every frame goes through enviar(), which rejects any header with bit 0x40 (write).
// Only these are ever sent: classic reads (net, header, reg, CRC8), history metadata (c0 10 02 01 01 ...)
// and history record reads (c0 10 07 01 02 00 01 <index> ...).
import Foundation
import IOKit.hid

func crc8(_ b: [UInt8]) -> UInt8 { var c: UInt8 = 0; for x in b { c ^= x; for _ in 0..<8 { c = (c & 0x80) != 0 ? (c << 1) ^ 0x07 : c << 1 } }; return c }
func crc16(_ b: [UInt8]) -> UInt16 { var c: UInt16 = 0; for x in b { c ^= UInt16(x) << 8; for _ in 0..<8 { c = (c & 0x8000) != 0 ? (c << 1) ^ 0x755B : c << 1 } }; return c }
func hex(_ a: [UInt8]) -> String { a.map { String(format: "%02x", $0) }.joined() }
func log(_ s: String) { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; print("[\(f.string(from: Date()))] \(s)"); fflush(stdout) }

let args = CommandLine.arguments
let vigilar = args.contains("--vigilar")
let pos = args.dropFirst().filter { $0 != "--vigilar" }
guard pos.count == 2 else { print("usage: iqos-sync [--vigilar] <data_dir> <tools_dir>"); exit(64) }
let datos = URL(fileURLWithPath: pos[pos.startIndex]), herr = URL(fileURLWithPath: pos[pos.startIndex + 1])
try? FileManager.default.createDirectory(at: datos, withIntermediateDirectories: true)

// MARK: HID transport
var acc: [UInt8] = []; var listo = false
var tamReport = 64  // output report size incl. ID: 64 on ILUMA / ILUMA ONE, 32 on some ILUMA i
let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 128)

func lectura(_ net: UInt8, _ cab: UInt8, _ reg: UInt8) -> [UInt8] { [net, cab, reg, crc8([cab, reg])] }
func extendida(_ cuerpo: [UInt8]) -> [UInt8] { let c = crc16(cuerpo); return [0xC0] + cuerpo + [UInt8(c & 0xff), UInt8(c >> 8)] }

/// Sends a read frame and waits for the full (reassembled) response. Never sends writes.
func enviar(_ dev: IOHIDDevice, _ cmd: [UInt8], esperar: TimeInterval = 1.0) -> [UInt8]? {
    precondition(cmd.count >= 4 && (cmd[1] & 0x40) == 0, "BLOCKED: write frame")
    if cmd[1] & 0x10 != 0 {  // extended: only the two history reads
        let cuerpo = Array(cmd[1..<(cmd.count - 2)])
        precondition(cuerpo == [0x10, 0x02, 0x01, 0x01] || (cuerpo.count == 9 && Array(cuerpo.prefix(6)) == [0x10, 0x07, 0x01, 0x02, 0x00, 0x01]),
                     "BLOCKED: extended frame not allowed")
    } else {
        precondition(cmd.count == 4 && (cmd[1] >> 2) & 3 == 0, "BLOCKED: simple reads only")
    }
    var r = [UInt8](repeating: 0, count: tamReport); r[0] = 0x3F; r[1] = UInt8(cmd.count)
    for (i, x) in cmd.enumerated() { r[2 + i] = x }
    for _ in 0..<3 {
        acc = []; listo = false
        guard IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, 0x3F, r, r.count) == kIOReturnSuccess else { return nil }
        let t0 = Date()
        while !listo && Date().timeIntervalSince(t0) < esperar { RunLoop.current.run(until: Date().addingTimeInterval(0.005)) }
        // acc = [net, header, reg/length, ...]. Response = bit 0x80; the register must match (hdr&3, reg).
        guard listo, acc.count >= 4, acc[1] & 0x80 != 0, acc[1] & 0x20 == 0 else { continue }
        if cmd[1] & 0x10 != 0 { if acc[1] & 0x10 != 0 { return acc } }
        else if (acc[1] & 0x03) == (cmd[1] & 0x03) && acc[2] == cmd[2] { return acc }
    }
    return nil
}

func u16(_ a: [UInt8], _ i: Int) -> Int { Int(a[i]) | Int(a[i + 1]) << 8 }
func u32(_ a: [UInt8], _ i: Int) -> Int { u16(a, i) | u16(a, i + 2) << 16 }

// MARK: sync
var sincronizando = false
func sincronizar(_ dev: IOHIDDevice) {
    if sincronizando { return }; sincronizando = true; defer { sincronizando = false }
    log("IQOS detected, reading…")
    IOHIDDeviceRegisterInputReportCallback(dev, buf, 128, { _, _, _, _, _, r, len in
        if r[0] == 0x40 && len >= 3 {
            let n = Int(r[1]) - 1, seq = r[2]
            if seq & 0x80 != 0 { acc = [] }
            for i in 0..<max(0, min(n, len - 3)) { acc.append(r[3 + i]) }
            if seq & 0x7f == 0 { listo = true }
        } else if r[0] == 0x3f && r[1] > 1 {
            acc = Array(UnsafeBufferPointer(start: r + 2, count: min(Int(r[1]), len - 2))); listo = true
        }
    }, nil)
    RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    tamReport = (IOHIDDeviceGetProperty(dev, kIOHIDMaxOutputReportSizeKey as CFString) as? Int).flatMap { $0 >= 8 ? $0 : nil } ?? 64

    var estado: [String: Any] = ["leido": ISO8601DateFormatter().string(from: Date())]
    let producto = (IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String) ?? "IQOS"
    // The ILUMA i reports itself as "THS 3.0 - IQOS 4.0I - …"
    estado["modelo"] = producto.range(of: #"4\.0\s*I\b"#, options: [.regularExpression, .caseInsensitive]) != nil ? "IQOS ILUMA i" : producto
    guard let s = enviar(dev, lectura(0xC0, 0x00, 0x03)) else { log("no answer to the serial number read (the IQOS may be asleep: unplug it, press the button and plug it back in)"); return }
    let serie = String(decoding: s[3..<(s.count - 1)].filter { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x61 && $0 <= 0x7A) }, as: UTF8.self)
    guard !serie.isEmpty else { log("empty serial number"); return }
    estado["serie"] = serie
    let archivo = datos.appendingPathComponent("archivo_\(serie).txt")
    log("\(estado["modelo"] ?? "IQOS") with serial …\(serie.suffix(4))")
    if let f = enviar(dev, lectura(0xC0, 0x00, 0x00)) { estado["firmware_bruto"] = hex(Array(f[3..<(f.count - 1)])) }
    if let c = enviar(dev, lectura(0xC9, 0x02, 0x21)), c.count >= 3 + 14 {
        let p = Array(c[3...]); estado["calentamientos_total"] = u32(p, 0); estado["uso_contador"] = u32(p, 6); estado["caladas_total"] = u32(p, 10)
    }
    if let b = enviar(dev, lectura(0xC0, 0x01, 0x60)), b.count >= 3 + 4 { estado["estado_60_bruto"] = hex(Array(b[3..<7])) }
    if let k = enviar(dev, lectura(0xC0, 0x01, 0x20)), k.count >= 4 { estado["cargando"] = k[3] == 1 }
    if let l = enviar(dev, lectura(0xC0, 0x00, 0x04)), l.count >= 7 { estado["bloqueado"] = l[3] != 0 }

    // Session history: download only what's new
    guard let m = enviar(dev, extendida([0x10, 0x02, 0x01, 0x01])), m.count >= 12 else {
        // Some models (ILUMA i over USB) don't share their history: keep the lifetime counter only.
        guard let total = estado["calentamientos_total"] else { log("no answer to the history metadata read"); return }
        estado["sin_historial"] = true
        if let j = try? JSONSerialization.data(withJSONObject: estado, options: [.prettyPrinted, .sortedKeys]) {
            try? j.write(to: datos.appendingPathComponent("estado_\(serie).json"))
        }
        log("this model doesn't share its history over USB, lifetime TEREAs: \(total)")
        regenerar(); return
    }
    let siguiente = Int(m[9]) | Int(m[10]) << 8 | Int(m[11]) << 16
    var ultimo = -1
    if let txt = try? String(contentsOf: archivo, encoding: .utf8) {
        for l in txt.split(separator: "\n") { if let i = Int(l.split(separator: "\t").first ?? ""), !l.hasSuffix("ERROR") { ultimo = max(ultimo, i) } }
    }
    log("records saved up to \(ultimo), the device is at \(siguiente - 1)")
    if !FileManager.default.fileExists(atPath: archivo.path) { FileManager.default.createFile(atPath: archivo.path, contents: nil) }
    let fh = try! FileHandle(forWritingTo: archivo); fh.seekToEndOfFile()
    var nuevos = 0, fallos = 0
    if ultimo + 1 < siguiente {
        for i in (ultimo + 1)..<siguiente {
            let idx: [UInt8] = [UInt8(i & 0xff), UInt8((i >> 8) & 0xff), UInt8((i >> 16) & 0xff)]
            if let d = enviar(dev, extendida([0x10, 0x07, 0x01, 0x02, 0x00, 0x01] + idx)), d.count > 10, Array(d[7..<10]) == idx {
                fh.write("\(i)\t\(hex(d))\n".data(using: .utf8)!); nuevos += 1
            } else { fallos += 1; if fallos > 20 { log("too many failures, stopping at \(i)"); break } }
        }
    }
    try? fh.close()
    estado["siguiente_indice"] = siguiente
    if let j = try? JSONSerialization.data(withJSONObject: estado, options: [.prettyPrinted, .sortedKeys]) {
        try? j.write(to: datos.appendingPathComponent("estado_\(serie).json"))
    }
    log("\(nuevos) new sessions, \(fallos) failures")

    regenerar()
}

/// Rebuilds the CSV and the dashboard.
func regenerar() {
    for (script, a) in [("dashboard.py", [datos.path])] {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        p.arguments = ["-I", herr.appendingPathComponent(script).path] + a
        do { try p.run(); p.waitUntilExit(); log("\(script): exit code \(p.terminationStatus)") } catch { log("\(script): \(error)") }
    }
}

// MARK: startup
let mgr = IOHIDManagerCreate(kCFAllocatorDefault, 0)
IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x2759] as CFDictionary)  // any Philip Morris IQOS
IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
if vigilar {
    IOHIDManagerRegisterDeviceMatchingCallback(mgr, { _, _, _, dev in
        // wait 2 s for the device to finish booting, then sync
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { sincronizar(dev) }
    }, nil)
    IOHIDManagerOpen(mgr, 0)
    log("watching: will update when an IQOS is plugged in")
    RunLoop.main.run()
} else {
    IOHIDManagerOpen(mgr, 0)
    guard let dev = (IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>)?.first else { log("IQOS not connected"); exit(1) }
    sincronizar(dev)
}
