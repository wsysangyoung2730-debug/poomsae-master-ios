import SwiftUI

@MainActor
private final class LinkForm: ObservableObject {
    @Published var joining = ""
    @Published var code = ""
    @Published var picking = false
    @Published var confirming = false
}

struct DeviceLinkView: View {
    @ObservedObject var link: DeviceLink
    @ObservedObject var library: ScoreLibrary
    @StateObject private var form = LinkForm()

    private var selected: ScoreRecord? {
        library.records.first { $0.id == link.selection }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let message = link.notice {
                        Label(message, systemImage: "info.circle")
                            .font(.callout)
                    }
                    VStack(spacing: 16) {
                        signal
                        connectionControls
                        if link.phase != .idle {
                            Button(link.isConnected ? "연결 해제" : "취소", role: .destructive) {
                                link.disconnect()
                            }
                            .frame(minHeight: 44)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 24))

                    if let transfer = link.incoming {
                        receivePanel(transfer)
                    }
                    sendPanel

                    Label("이 기기에서 선택한 기록만 공유해요. 상대 기기에서 저장을 확인하면 전송이 완료돼요. 앱을 백그라운드로 보내면 연결이 종료돼요.",
                          systemImage: "lock.shield")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.pmBackground.ignoresSafeArea())
            .navigationTitle("기기 연결")
            .onChange(of: link.phase) {
                form.joining = ""
                form.code = ""
                form.confirming = false
            }
            .onChange(of: link.nearby) {
                if !link.nearby.contains(form.joining) { form.joining = ""; form.code = "" }
            }
            .sheet(isPresented: $form.picking) {
                NavigationStack {
                    List(library.records) { record in
                        Button {
                            link.prepareToSend(record)
                            form.picking = false
                        } label: {
                            preview(record)
                        }
                        .buttonStyle(.plain)
                    }
                    .navigationTitle("보낼 기록 선택")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("닫기") { form.picking = false }
                        }
                    }
                }
            }
            .alert("채점 기록을 보낼까요?", isPresented: $form.confirming, presenting: selected) { record in
                Button("보내기") {
                    if selected?.id == record.id { link.send(record) }
                }
                Button("취소", role: .cancel) {}
            } message: { record in
                if case .connected(let name) = link.phase {
                    Text("\(name) 기기에 ‘\(record.title)’의 경기 일시, 품새, 선수 이름과 세부 점수를 보냅니다.")
                }
            }
        }
        .tint(.pmAccent)
        .preferredColorScheme(.dark)
    }

    private var signal: some View {
        VStack(spacing: 8) {
            ZStack {
                ForEach([64.0, 88.0, 112.0], id: \.self) { diameter in
                    Circle()
                        .stroke(Color.pmAccent.opacity(0.85 - diameter / 150), lineWidth: 1)
                        .frame(width: diameter, height: diameter)
                }
                Image(systemName: link.isConnected ? "link" : "antenna.radiowaves.left.and.right")
                    .font(.title2.bold())
                    .foregroundStyle(Color.pmAccent)
            }
            .accessibilityHidden(true)
            Text(link.statusText)
                .font(.title2.bold())
            Text("내 기기  \(link.localName)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var connectionControls: some View {
        switch link.phase {
        case .idle:
            hint("두 iPhone에서 품새 마스터를 열고, 한쪽은 연결 열기, 다른 쪽은 기기 찾기를 선택하세요.")
            HStack(spacing: 10) {
                Button("연결 열기") { link.host() }
                    .buttonStyle(LinkButtonStyle())
                Button("기기 찾기") { link.browse() }
                    .buttonStyle(LinkButtonStyle(primary: false))
            }
        case .hosting(let key):
            hint("상대 기기의 기기 찾기에서 \(link.localName)을 선택한 뒤 이 코드를 입력하세요.")
            Text(stride(from: 0, to: key.count, by: 4).map { String(key.dropFirst($0).prefix(4)) }.joined(separator: " "))
                .font(.system(.title3, design: .monospaced).bold())
                .foregroundStyle(Color.pmAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityLabel("연결 코드 " + key.map(String.init).joined(separator: " "))
        case .browsing:
            if link.nearby.isEmpty {
                ProgressView()
                hint("상대 기기에서 연결 열기를 눌러 주세요. 검색되지 않으면 Wi-Fi와 로컬 네트워크 권한을 확인하세요.")
            } else {
                ForEach(link.nearby, id: \.self) { name in
                    Button {
                        if form.joining != name { form.code = "" }
                        form.joining = name
                    } label: {
                        HStack {
                            Label(name, systemImage: "iphone")
                            Spacer()
                            Image(systemName: form.joining == name ? "checkmark.circle.fill" : "circle")
                        }
                        .frame(minHeight: 44)
                    }
                }
                if !form.joining.isEmpty {
                    SecureField("상대 기기의 연결 코드 16자", text: $form.code)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(Color.pmBackground, in: RoundedRectangle(cornerRadius: 14))
                        .onChange(of: form.code) { form.code = DeviceLink.normalize(form.code) }
                    Button("연결 요청  \(form.code.count)/16") { link.join(form.joining, code: form.code) }
                        .buttonStyle(LinkButtonStyle())
                        .disabled(form.code.count != 16)
                }
            }
        case .negotiating:
            ProgressView()
            hint("연결 코드와 상대 기기의 승인을 기다리고 있어요.")
        case .invited(let name):
            hint("\(name) 기기에서 요청을 보냈어요. 상대 화면의 기기 번호가 일치할 때만 수락하세요.")
            Button("연결 수락") { link.accept() }
                .buttonStyle(LinkButtonStyle())
        case .connected:
            EmptyView()
        }
    }

    private func receivePanel(_ transfer: ScoreTransfer) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("받은 기록", systemImage: "tray.and.arrow.down.fill").font(.headline)
            preview(transfer.record)
            HStack {
                Button("거절") { link.respond(save: false) }
                    .buttonStyle(LinkButtonStyle(primary: false))
                Button("보관함에 저장") { link.respond(save: true) }
                    .buttonStyle(LinkButtonStyle())
            }
        }
        .padding(18)
        .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 20))
        .id(transfer.id)
    }

    private var sendPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("기록 보내기", systemImage: "paperplane.fill").font(.headline)
                Spacer()
                if selected != nil, link.sending == nil {
                    Button("선택 해제") { link.clearSelection() }.frame(minHeight: 44)
                }
            }
            if let selected {
                preview(selected)
                if link.sending != nil {
                    HStack {
                        ProgressView()
                        Text("상대 기기의 저장 확인 대기 중")
                    }
                    .font(.callout)
                } else if link.isConnected {
                    Button("선택한 기록 보내기") { form.confirming = true }
                        .buttonStyle(LinkButtonStyle())
                } else {
                    Text("기기를 연결하면 이 기록을 보낼 수 있어요.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            } else if library.records.isEmpty {
                Text("채점을 마치고 기록을 저장하면 여기서 보낼 수 있어요.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Button("보관함에서 선택") { form.picking = true }
                    .buttonStyle(LinkButtonStyle(primary: false))
            }
        }
        .padding(18)
        .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 20))
    }

    private func preview(_ record: ScoreRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(record.title).font(.headline)
            Text("\(record.poomsae) · \(record.date.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(Side.allCases, id: \.self) { side in
                HStack {
                    Circle().fill(side.tint).frame(width: 9, height: 9)
                    Text(side == .blue ? "청" : "홍").bold()
                    Text(record.playerNameBesideLabel(for: side))
                    Spacer()
                    Text(record.round[side].total.map(points) ?? "—").monospacedDigit()
                }
                .font(.subheadline)
            }
        }
        .contentShape(Rectangle())
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct LinkButtonStyle: ButtonStyle {
    var primary = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(primary ? Color.pmBackground : .pmAccent)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(primary ? Color.pmAccent : Color.pmAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}
