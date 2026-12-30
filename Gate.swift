import SwiftUI
import Security

private enum Vault {
    static func query(_ name: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "QILZEN.3105",
         kSecAttrAccount as String: name]
    }
    static func read(_ name: String) -> String? {
        var q = query(name)
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func save(_ name: String, _ value: String) -> Bool {
        var q = query(name)
        let attrs = [kSecValueData as String: Data(value.utf8)]
        let status = SecItemUpdate(q as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        q[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

struct LicenseGate: View {
    let endpoint: URL
    @State private var expires: Date?
    private var keyName: String { "key." + endpoint.absoluteString }
    @Environment(\.scenePhase) private var phase
    @State private var key = ""
    @State private var allowed = false
    @State private var busy = false
    @State private var message = ""
    @State private var requestID = UUID()
    private struct ResultData: Decodable { let ok: Bool?; let error: String?; let expires: Double? }
    var body: some View {
        ZStack {
            if allowed && phase == .active { VStack(spacing: 18) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 64)).foregroundColor(.mint)
                Text("คีย์ใช้งานได้").font(.title.bold())
                if let end = expires {
                    Text("หมดอายุ " + end.formatted(date: .abbreviated, time: .shortened))
                } else { Text("สิทธิ์ถาวร") }
                Text("ผูกกับอุปกรณ์นี้แล้ว").foregroundColor(.secondary)
                Button("ตรวจอีกครั้ง") { Task { await check(key) } }.disabled(busy)
                Button("เปลี่ยนคีย์") {
                    _ = SecItemDelete(Vault.query(keyName) as CFDictionary)
                    allowed = false
                    key = ""
                }.disabled(busy)
            } }
            else {
                VStack(spacing: 20) {
                    Text("QILZEN KEY").font(.title.bold())
                    SecureField("กรอกคีย์", text: $key).textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled().disabled(busy)
                    Button("ยืนยันคีย์") { Task { await check(key) } }
                        .buttonStyle(.borderedProminent).disabled(busy || key.isEmpty)
                    if busy { ProgressView() }
                    Text(message)
                    Link("ติดต่อแอดมิน", destination: URL(string:"https://www.instagram.com/qillzen/")!)
                }.padding()
            }
        }
        .task(id: phase) {
            requestID = UUID()
            allowed = false
            busy = false
            guard phase == .active else { return }
            if let saved = Vault.read(keyName) { key = saved; await check(saved) }
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 60_000_000_000) } catch { return }
                if allowed { await check(key) }
            }
        }
    }
    @MainActor private func check(_ entered: String) async {
        guard !busy, phase == .active, endpoint.scheme == "https" else { return }
        let id = UUID()
        requestID = id
        busy = true
        defer { if id == requestID { busy = false } }
        let device = Vault.read("device." + endpoint.absoluteString) ?? UUID().uuidString
        guard Vault.save("device." + endpoint.absoluteString,device) else {
            allowed = false; message = "บันทึกรหัสเครื่องไม่ได้"; return
        }
        do {
            var req = URLRequest(url: endpoint, timeoutInterval: 12)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField:"Content-Type")
            req.httpBody = try JSONEncoder().encode(["key":entered,"device":device])
            let (data,response) = try await URLSession.shared.data(for:req)
            guard requestID == id, !Task.isCancelled, phase == .active else { return }
            let result = try JSONDecoder().decode(ResultData.self,from:data)
            expires = result.expires.map { Date(timeIntervalSince1970: $0 / 1000) }
            allowed = (response as? HTTPURLResponse)?.statusCode == 200 && result.ok == true && Vault.save(keyName,entered)
            message = allowed ? "" : (["device":"ผูกกับเครื่องอื่นแล้ว","expired":"คีย์หมดอายุ","blocked":"คีย์ถูกระงับ","invalid":"ไม่พบคีย์","input":"ตรวจรูปแบบคีย์อีกครั้ง"][result.error ?? ""] ?? "ตรวจสอบคีย์ไม่ได้")
        } catch {
            if requestID == id { allowed = false; message = "เชื่อมต่อไม่ได้ กรุณาลองใหม่" }
        }
    }
}
