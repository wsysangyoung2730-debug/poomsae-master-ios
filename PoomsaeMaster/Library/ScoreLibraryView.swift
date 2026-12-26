import SwiftUI

struct ScoreLibraryView: View {
    @ObservedObject var library: ScoreLibrary
    let start: (UUID?) -> Void
    let send: ((ScoreRecord) -> Void)?

    private enum Scope: Hashable {
        case all, unfiled, folder(UUID)
    }

    private enum Deletion {
        case folder(ScoreFolder), record(ScoreRecord)
    }

    private struct FolderEdit: Identifiable {
        let id = UUID()
        var folder: ScoreFolder?
        var movingRecord: UUID?
    }

    @State private var scope = Scope.all
    @State private var query = ""
    @State private var editor: FolderEdit?
    @State private var deletion: Deletion?
    @State private var failure: String?

    private var folder: ScoreFolder? {
        guard case .folder(let id) = scope else { return nil }
        return library.folders.first { $0.id == id }
    }

    private var visibleRecords: [ScoreRecord] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return library.records.filter { record in
            switch scope {
            case .all: break
            case .unfiled: guard record.folderID == nil else { return false }
            case .folder(let id): guard record.folderID == id else { return false }
            }
            return text.isEmpty || [record.title, record.poomsae, record.blueName, record.redName]
                .contains { $0.localizedStandardContains(text) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let message = library.loadError {
                    ContentUnavailableView {
                        Label("보관함을 열 수 없어요", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("다시 불러오기") { library.reload() }
                    }
                } else {
                    records
                }
            }
            .background(Color.pmBackground.ignoresSafeArea())
            .navigationTitle("보관함")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "경기명, 품새, 선수 이름")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("새 폴더", systemImage: "folder.badge.plus") { editor = FolderEdit() }
                        .disabled(library.loadError != nil)
                }
            }
        }
        .tint(.pmAccent)
        .preferredColorScheme(.dark)
        .sheet(item: $editor) { edit in
            FolderEditor(folder: edit.folder) { name in
                if let folder = edit.folder {
                    try library.renameFolder(folder.id, to: name)
                } else {
                    scope = .folder(try library.createFolder(name, moving: edit.movingRecord))
                    query = ""
                }
            }
        }
        .alert("삭제할까요?", isPresented: Binding(
            get: { deletion != nil }, set: { if !$0 { deletion = nil } }
        ), presenting: deletion) { item in
            Button("삭제", role: .destructive) { remove(item) }
            Button("취소", role: .cancel) {}
        } message: { item in
            switch item {
            case .folder(let folder):
                Text("‘\(folder.name)’ 폴더의 채점 기록은 미분류로 이동합니다.")
            case .record(let record):
                Text("이 기기에서 ‘\(record.title)’ 기록을 삭제하면 복구할 수 없어요.")
            }
        }
        .alert("저장하지 못했어요", isPresented: Binding(
            get: { failure != nil }, set: { if !$0 { failure = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    private var records: some View {
        let filtered = visibleRecords
        return ScrollView {
            folderPicker
            LazyVStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text(folder?.name ?? (scope == .all ? "전체 기록" : "미분류"))
                        .font(.headline).lineLimit(1)
                    Text("\(filtered.count)").font(.headline).foregroundStyle(Color.pmAccent)
                    if let folder {
                        Menu {
                            Button("이름 변경", systemImage: "pencil") { editor = FolderEdit(folder: folder) }
                            Button("폴더 삭제", systemImage: "trash", role: .destructive) {
                                deletion = .folder(folder)
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("폴더 관리")
                    }
                    Spacer(minLength: 0)
                    if !filtered.isEmpty || !query.isEmpty {
                        Button("새 채점", systemImage: "plus") { start(folder?.id) }
                            .font(.subheadline.bold()).frame(minHeight: 44).fixedSize()
                    }
                }
                .frame(minHeight: 44)

                if filtered.isEmpty {
                    if query.isEmpty {
                        ContentUnavailableView {
                            Label("채점 기록이 없어요", systemImage: "list.clipboard")
                        } description: {
                            Text(folder == nil ? "채점을 마치고 기록을 저장해 보세요." : "새 채점을 시작하거나 다른 기록을 이 폴더로 옮겨 보세요.")
                        } actions: {
                            Button("새 채점", systemImage: "plus") { start(folder?.id) }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .foregroundStyle(Color.pmBackground)
                        }
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }

                ForEach(filtered) { record in
                    recordRow(record)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var folderPicker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(.all, "전체", "square.grid.2x2.fill")
                    chip(.unfiled, "미분류", "tray.fill")
                    ForEach(library.folders) { item in
                        chip(.folder(item.id), item.name, "folder.fill")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .onChange(of: scope) { _, selected in
                withAnimation { proxy.scrollTo(selected, anchor: .center) }
            }
        }
    }

    private func chip(_ target: Scope, _ name: String, _ icon: String) -> some View {
        let selected = target == scope
        return Button {
            scope = target
        } label: {
            Label(name, systemImage: icon)
                .font(.subheadline.bold())
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(selected ? Color.pmAccent : .pmPanel, in: Capsule())
                .foregroundStyle(selected ? Color.pmBackground : .white)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .id(target)
    }

    private func recordRow(_ record: ScoreRecord) -> some View {
        HStack(spacing: 4) {
            NavigationLink {
                RecordDetailView(record: record, send: send)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text(record.poomsae).fontWeight(.bold).foregroundStyle(Color.pmAccent)
                        Text(record.date, format: .dateTime.month().day().hour().minute())
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    Text(record.title).font(.headline).lineLimit(2)
                    ForEach(Side.allCases, id: \.self) { side in
                        HStack {
                            Text(side == .blue ? "청" : "홍")
                                .font(.caption.bold()).padding(4)
                                .background(side.tint.opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
                            Text(record.playerNameBesideLabel(for: side)).font(.subheadline).lineLimit(1)
                            Spacer()
                            Text(record.round[side].total.map(points) ?? "—")
                                .font(.system(.title3, design: .rounded, weight: .heavy)).monospacedDigit()
                        }
                    }
                    if scope == .all, let name = library.folders.first(where: { $0.id == record.folderID })?.name {
                        Label(name, systemImage: "folder")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                Menu("폴더 이동", systemImage: "folder") {
                    Button("새 폴더로 이동", systemImage: "folder.badge.plus") {
                        editor = FolderEdit(movingRecord: record.id)
                    }
                    destinationButton(record, to: nil)
                    ForEach(library.folders) { item in
                        destinationButton(record, to: item)
                    }
                }
                if let send {
                    Button("기기로 전송", systemImage: "paperplane") { send(record) }
                }
                Button("기록 삭제", systemImage: "trash", role: .destructive) {
                    deletion = .record(record)
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(record.title) 관리")
        }
        .padding(.vertical, 16).padding(.leading, 16).padding(.trailing, 4)
        .background(Color.pmPanel, in: RoundedRectangle(cornerRadius: 20))
    }

    private func destinationButton(_ record: ScoreRecord, to target: ScoreFolder?) -> some View {
        let current = target?.id == record.folderID
        return Button(target?.name ?? "미분류", systemImage: current ? "checkmark" : "folder") {
            do { try library.move(record.id, to: target?.id) }
            catch { failure = error.localizedDescription }
        }
        .disabled(current)
    }

    private func remove(_ item: Deletion) {
        do {
            switch item {
            case .folder(let folder):
                try library.deleteFolder(folder.id)
                scope = .unfiled
            case .record(let record):
                try library.deleteRecord(record.id)
            }
        } catch {
            failure = error.localizedDescription
        }
    }
}

private struct FolderEditor: View {
    let folder: ScoreFolder?
    let save: (String) throws -> Void
    @State private var name = ""
    @State private var errorMessage: String?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("폴더 이름", text: $name)
                        .focused($focused).submitLabel(.done).onSubmit(submit)
                } footer: {
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    } else {
                        Text("\(name.count) / 32")
                    }
                }
                .listRowBackground(Color.pmPanel)
            }
            .scrollContentBackground(.hidden)
            .background(Color.pmBackground.ignoresSafeArea())
            .navigationTitle(folder == nil ? "새 폴더" : "폴더 이름 변경")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: submit)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                name = folder?.name ?? ""
                focused = true
            }
        }
        .presentationDetents([.medium, .large])
        .tint(.pmAccent)
        .preferredColorScheme(.dark)
    }

    private func submit() {
        do {
            try save(name)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
