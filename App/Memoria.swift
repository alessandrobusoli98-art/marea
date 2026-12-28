import Darwin
import Foundation

/// RAM del Mac letta dal kernel, con lo stesso criterio di «Memoria utilizzata» in Monitoraggio Attività.
enum Memoria {
    private static let host = mach_host_self()   // ogni chiamata aggiunge un riferimento alla porta: ne basta una

    static func leggi() -> Lettura? {
        var s = vm_statistics64()
        var n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let esito = withUnsafeMutablePointer(to: &s) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(host, HOST_VM_INFO64, $0, &n) }
        }
        guard esito == KERN_SUCCESS else { return nil }
        // App (senza la parte eliminabile) + riservata al sistema + compressa. La cache dei file non conta.
        let pagine = Double(s.internal_page_count) - Double(s.purgeable_count) + Double(s.wire_count) + Double(s.compressor_page_count)
        return Interpreta.ram(usata: pagine * Double(getpagesize()),
                              totale: Double(ProcessInfo.processInfo.physicalMemory),
                              pressione: sistema("kern.memorystatus_vm_pressure_level", Int32(1)),
                              swap: Double(sistema("vm.swapusage", xsw_usage()).xsu_used))
    }

    private static func sistema<T: BitwiseCopyable>(_ nome: String, _ iniziale: T) -> T {
        var v = iniziale, n = MemoryLayout<T>.size
        return sysctlbyname(nome, &v, &n, nil, 0) == 0 ? v : iniziale
    }
}
