import SwiftUI

struct PrivacyAndSupportView: View {
    private let documents = URL(string: "https://github.com/wsysangyoung2730-debug/poomsae-master-ios/blob/main/")!

    var body: some View {
        List {
            Section("이 iPhone에 저장되는 정보") {
                Text("경기명, 일시, 선수 이름, 품새, 점수와 폴더는 보관함에 저장됩니다. 선수 이름을 비워 두거나 별칭을 써도 됩니다.")
                Text("개발자는 앱에서 채점 기록을 수집하거나 사용자를 추적하지 않습니다. 기기 설정에 따라 기록이 백업에 포함될 수 있습니다.")
            }
            Section("기기 연결") {
                Text("로컬 네트워크 접근은 주변 기기와 기록을 주고받을 때만 필요합니다. 허용하지 않아도 채점과 저장을 할 수 있습니다.")
                Text("상대방과 연결하고 전송을 확인하면 선택한 경기의 이름, 일시, 선수 이름, 품새와 점수가 전달됩니다. 폴더는 제외됩니다. 공유 권한과 받는 기기를 먼저 확인하세요.")
            }
            Section("기록 삭제") {
                Text("보관함에서 해당 기록을 삭제하세요. 폴더만 지우면 기록은 미분류로 옮겨집니다. 상대 기기에 저장된 사본은 그 기기에서 따로 삭제해야 합니다.")
            }
            Section("자세히 알아보기") {
                Link("개인정보 처리방침 전문", destination: documents.appending(path: "PRIVACY.md"))
                Link("사용 방법 및 문의", destination: documents.appending(path: "SUPPORT.md"))
            }
        }
        .navigationTitle("개인정보 처리방침 및 지원")
        .navigationBarTitleDisplayMode(.inline)
    }
}
