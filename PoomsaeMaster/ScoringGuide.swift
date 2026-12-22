import SwiftUI

struct ScoringGuide: View {
    var body: some View {
        List {
            Section("채점 방법") {
                Text("왼쪽은 청, 오른쪽은 홍입니다. 감점 바로 옆의 화살표로 같은 종류의 감점 한 건을 취소합니다. 실수가 없으면 ‘감점 없음’을 누르세요.")
                Text("가운데에서 청 또는 홍을 고르고 표현력 세 항목을 각각 누르거나 밀어서 입력하세요.")
                Text("‘최대’는 아직 입력하지 않은 항목을 모두 만점으로 봤을 때의 점수입니다. 정확도와 표현력 입력이 끝나면 실제 합계가 표시됩니다.")
            }
            Section("정확도 · 4.0점") {
                LabeledContent("작은 실수", value: "−0.1점")
                LabeledContent("큰 실수", value: "−0.3점")
            }
            Section("표현력 · 6.0점") {
                ForEach(Criterion.allCases, id: \.self) { criterion in
                    LabeledContent(criterion.rawValue, value: "최대 2.0점")
                }
            }
            Section {
                Link("대한태권도협회 품새 경기규칙 (2026년)",
                     destination: URL(string: "https://www.koreataekwondo.co.kr/d008/post/4407")!)
            } footer: {
                Text("공인품새 개인 연습용 채점 기준입니다.")
            }
        }
    }
}
