import SwiftUI

struct ScoringGuide: View {
    var body: some View {
        List {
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
