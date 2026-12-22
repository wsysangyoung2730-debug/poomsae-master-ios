import SwiftUI

struct MatchSettingsView: View {
    @ObservedObject var library: ScoreLibrary
    let start: (MatchSetup) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var setup: MatchSetup
    @State private var creatingFolder = false
    @State private var folderName = ""
    @State private var folderError: String?

    private let blackBeltForms = ["고려", "금강", "태백", "평원", "십진", "지태", "천권", "한수", "일여"]

    init(library: ScoreLibrary, setup: MatchSetup, start: @escaping (MatchSetup) -> Void) {
        self.library = library
        self.start = start
        _setup = State(initialValue: setup)
    }

    private var validated: MatchSetup {
        var result = setup
        result.title = result.title.trimmingCharacters(in: .whitespacesAndNewlines)
        result.blueName = result.blueName.trimmingCharacters(in: .whitespacesAndNewlines)
        result.redName = result.redName.trimmingCharacters(in: .whitespacesAndNewlines)
        return result
    }

    private var warning: String? {
        let match = validated
        if match.title.count > 80 { return "경기명은 80자까지 입력할 수 있어요." }
        if max(match.blueName.count, match.redName.count) > 40 { return "선수 이름은 40자까지 입력할 수 있어요." }
        if [match.title, match.blueName, match.redName].contains(where: {
            $0.rangeOfCharacter(from: CharacterSet.newlines.union(.controlCharacters)) != nil
        }) {
            return "경기명과 선수 이름을 한 줄로 입력해 주세요."
        }
        if let id = match.folderID, !library.folders.contains(where: { $0.id == id }) {
            return "저장할 폴더를 다시 선택해 주세요."
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("경기 정보") {
                    TextField("경기명 (선택)", text: $setup.title)
                    Picker("품새", selection: $setup.poomsae) {
                        Section("유급자") {
                            ForEach(1...8, id: \.self) { number in
                                let name = "태극 \(number)장"
                                Text(name).tag(name)
                            }
                        }
                        Section("유단자") {
                            ForEach(blackBeltForms, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                    }
                    .pickerStyle(.menu)
                }
                .listRowBackground(Color.pmPanel)

                Section {
                    athlete(.blue, name: $setup.blueName)
                    athlete(.red, name: $setup.redName)
                } header: {
                    Text("선수")
                } footer: {
                    Text("이름을 비워 두면 ‘청 선수’와 ‘홍 선수’로 표시해요.")
                }
                .listRowBackground(Color.pmPanel)

                Section {
                    Picker("저장 폴더", selection: $setup.folderID) {
                        Text("미분류").tag(UUID?.none)
                        ForEach(library.folders) { folder in
                            Text(folder.name).tag(Optional(folder.id))
                        }
                    }
                    .pickerStyle(.menu)

                    Button("새 폴더", systemImage: "folder.badge.plus") {
                        folderName = ""
                        creatingFolder = true
                    }
                } header: {
                    Text("기록")
                } footer: {
                    if let folderError {
                        Text(folderError).foregroundStyle(.red)
                    }
                }
                .listRowBackground(Color.pmPanel)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(Color.pmBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    if let warning {
                        Text(warning)
                            .font(.subheadline).foregroundStyle(.red)
                    }
                    Button {
                        start(validated)
                    } label: {
                        Label("채점 시작", systemImage: "iphone.landscape")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                            .foregroundStyle(Color.pmBackground)
                            .background(Color.pmAccent, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .disabled(warning != nil)
                    .opacity(warning == nil ? 1 : 0.45)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Color.pmBackground)
            }
            .navigationTitle("경기 설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
            }
            .alert("새 폴더", isPresented: $creatingFolder) {
                TextField("폴더 이름", text: $folderName)
                Button("취소", role: .cancel) {}
                Button("생성") {
                    do {
                        setup.folderID = try library.createFolder(folderName)
                        folderError = nil
                    } catch {
                        folderError = error.localizedDescription
                    }
                }
                .disabled(folderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .preferredColorScheme(.dark)
        .tint(.pmAccent)
    }

    private func athlete(_ side: Side, name: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(side.label)
                .font(.subheadline.bold()).foregroundStyle(.white)
                .padding(7)
                .background(side.fill, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            TextField("\(side.name) 이름", text: name)
                .autocorrectionDisabled()
                .accessibilityLabel("\(side.name) 이름")
        }
        .frame(minHeight: 38)
    }
}
