import Darwin
import Foundation
import Security

// Une session d'IA garde le serveur MCP ouvert des jours : après une mise à jour de l'appli, il se relance lui-même (execv : même processus,
// mêmes tuyaux), entre deux demandes, sans que l'IA ait à redémarrer.

/// Le programme sur disque a-t-il été remplacé par une version complète et signée par la même équipe ?
final class SelfReload {
    private struct Mark: Equatable { var inode: UInt64; var mtime: Int; var mtimeNano: Int; var size: Int64 }
    private let path: String
    private let launch: Mark?
    private let team: String?
    private var rejected: Mark?                         // remplaçant déjà examiné et refusé : pas de nouvel examen tant qu'il ne change pas
    private var rejectedAt = Date.distantPast

    init() {
        var size: UInt32 = 0
        _NSGetExecutablePath(nil, &size)
        var buffer = [CChar](repeating: 0, count: Int(size) + 1)
        path = _NSGetExecutablePath(&buffer, &size) == 0 ? String(cString: buffer) : CommandLine.arguments[0]
        launch = Self.mark(path)
        team = Self.team(path)
    }

    private static func mark(_ path: String) -> Mark? {
        var st = stat()
        guard stat(path, &st) == 0, st.st_mode & S_IXUSR != 0 else { return nil }
        return Mark(inode: UInt64(st.st_ino), mtime: st.st_mtimespec.tv_sec, mtimeNano: st.st_mtimespec.tv_nsec, size: Int64(st.st_size))
    }

    /// Équipe de signature ; nil si non signé ou si la signature est invalide (copie en cours, fichier altéré).
    private static func validCode(_ path: String) -> SecStaticCode? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), nil) == errSecSuccess else { return nil }
        return code
    }
    private static func team(_ path: String) -> String? {
        guard let code = validCode(path) else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return nil }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }

    private func replacementReady() -> Bool {
        guard let launch, let now = Self.mark(path), now != launch else { return false }
        if now == rejected, Date().timeIntervalSince(rejectedAt) < 30 { return false }
        guard Self.validCode(path) != nil, Self.team(path) == team, Self.mark(path) == now else { rejected = now; rejectedAt = Date(); return false }
        return true
    }

    /// Relance sur la nouvelle version si elle est prête ; ne revient que si ce n'est pas le cas (ou en cas d'échec : on continue avec l'ancienne).
    func reloadIfReplaced(client: String, initialized: Bool) {
        guard replacementReady() else { return }
        setenv("MTAPES_MCP_CLIENT", client, 1)
        setenv("MTAPES_MCP_INITIALIZED", initialized ? "1" : "0", 1)
        var argv: [UnsafeMutablePointer<CChar>?] = ([path] + CommandLine.arguments.dropFirst()).map { strdup($0) }
        argv.append(nil)
        execv(path, &argv)
        argv.forEach { free($0) }
        Self.clearState()
        rejected = Self.mark(path); rejectedAt = Date()
    }

    /// État transmis par l'ancienne version, retiré aussitôt de l'environnement.
    static func inherited() -> (client: String, initialized: Bool)? {
        defer { clearState() }
        guard let c = getenv("MTAPES_MCP_CLIENT") else { return nil }
        return (String(cString: c), getenv("MTAPES_MCP_INITIALIZED").map { String(cString: $0) } == "1")
    }
    private static func clearState() { unsetenv("MTAPES_MCP_CLIENT"); unsetenv("MTAPES_MCP_INITIALIZED") }
}

/// Lecture ligne à ligne sans tampon caché : quand rien n'est en attente ici, tout le reste est encore dans le tuyau et survit à execv.
final class LineInput {
    private var buffer = Data()
    var isEmpty: Bool { buffer.isEmpty }

    /// Prochaine ligne ; `idle` est appelé quand aucun octet n'est en attente (avant chaque lecture et toutes les 15 s). nil : fin de l'entrée.
    func next(idle: () -> Void) -> Data? {
        while true {
            if let nl = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<nl])
                buffer = Data(buffer[buffer.index(after: nl)...])
                return line
            }
            var fd = pollfd(fd: 0, events: Int16(POLLIN), revents: 0)
            let n = poll(&fd, 1, 15_000)
            if buffer.isEmpty { idle() }
            if n < 0 { if errno == EINTR { continue }; return nil }
            if n == 0 { continue }
            var chunk = [UInt8](repeating: 0, count: 65536)
            let got = read(0, &chunk, chunk.count)
            if got < 0 { if errno == EINTR || errno == EAGAIN { continue }; return nil }
            if got == 0 { defer { buffer.removeAll() }; return buffer.isEmpty ? nil : buffer }
            buffer.append(contentsOf: chunk[0..<got])
        }
    }
}
