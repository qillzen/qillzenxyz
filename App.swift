import SwiftUI

@main
struct QilzenApp: App {
    @AppStorage("server") private var host = ""
    @State private var domain = ""
    @State private var preview = false
    var body: some Scene {
        WindowGroup {
            ZStack {
                LinearGradient(colors: [Color(red: 0.05, green: 0.18, blue: 0.19), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
                VStack(spacing: 22) {
                    Text("◈  Q I L Z E N").font(.headline).foregroundColor(.mint)
                    Spacer()
                    if !host.isEmpty, let endpoint = URL(string: "https://" + host + "/api/verify") {
                        LicenseGate(endpoint: endpoint).id(host)
                        Spacer()
                        Text(host).font(.caption)
                        Button("เปลี่ยนเซิร์ฟเวอร์") { domain = host; host = "" }
                    } else if preview {
                        Image(systemName: "key.fill").font(.largeTitle)
                        Text("ตัวอย่างหน้าสถานะ").font(.title.bold())
                        Text("โหมดสาธิต • ยังไม่ได้ตรวจคีย์จริง")
                        Text("แพ็กเกจ 30 วัน").foregroundColor(.mint)
                        Spacer()
                        Button("กลับ") { preview = false }
                    } else {
                        Image(systemName: "lock.shield").font(.system(size: 72))
                        Text("ตั้งค่าเซิร์ฟเวอร์").font(.title.bold())
                        Text("ระบุโดเมนที่คุณติดตั้งระบบคีย์ไว้").foregroundColor(.secondary)
                        TextField("keys.example.com", text: $domain)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .keyboardType(.URL).textFieldStyle(.roundedBorder)
                        Button("ดำเนินการต่อ") { host = domain.lowercased() }
                            .buttonStyle(.borderedProminent)
                            .disabled(domain.range(of: #"^([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,63}$"#, options: .regularExpression) == nil)
                        Button("ดูตัวอย่างโดยไม่เชื่อมต่อ") { preview = true }
                        Spacer()
                    }
                }.padding(24)
            }.preferredColorScheme(.dark).tint(.mint)
        }
    }
}
