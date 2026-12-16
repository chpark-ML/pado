import SwiftUI

struct InputSetup: View {
    @ObservedObject var model: Studio
    @State private var confirmingReset = false
    private var accent: Color { model.sound.accent }
    private var granted: Bool { model.hasInputAccess }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Keycap(sound: model.sound, size: 74)
                .accessibilityHidden(true)
            Text(granted ? "입력 장치에 연결하는 중" : "다른 앱에서도 소리 듣기")
                .font(.system(size: 21, weight: .bold)).padding(.top, 14)
            Text(
                granted
                    ? "입력 모니터링은 허용되어 있습니다. 자동으로 다시 연결하고 있어요. 계속 기다리는 경우 Pado를 종료한 뒤 다시 여세요."
                    : "켜 둔 키보드, 클릭, 스크롤 입력에 맞춰 소리를 내요.\n입력 내용은 저장하거나 전송하지 않습니다."
            )
            .font(.system(size: 13)).lineSpacing(3).foregroundStyle(Color.quiet)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8).padding(.top, 9)

            if !granted {
                VStack(alignment: .leading, spacing: 12) {
                    step("1", "입력 모니터링에서 ‘\(InputAccess.appName)’ 항목을 켜세요.")
                    step("2", "안내가 뜨면 ‘종료 및 다시 열기’를 선택하세요.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
                .padding(.top, 18)
            }
            Spacer(minLength: 12)
            if let error = model.accessError {
                Text(error).font(.system(size: 12)).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true).padding(.bottom, 8)
            }
            if confirmingReset && !granted {
                Text("\(InputAccess.appName)의 입력 모니터링 권한만 초기화합니다. 계속하려면 시스템 설정에서 다시 허용해야 합니다.")
                    .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
                HStack(spacing: 10) {
                    action("취소", color: .white) { confirmingReset = false }
                    action("초기화 후 다시 요청", color: .orange) {
                        confirmingReset = false
                        Task { await model.resetInputAccess() }
                    }
                }
            } else {
                action(granted ? "다시 연결하기" : "입력 모니터링 설정 열기", color: accent) {
                    model.connect()
                }
                Button("Pado 안에서만 사용") { model.setBackground(false) }
                    .font(.system(size: 13, weight: .medium)).frame(height: 38)
                if model.previouslyRequested && !granted {
                    Button("이미 켰는데도 안 되나요?  권한 복구") { confirmingReset = true }
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(accent)
                        .frame(height: 26)
                }
            }
            Spacer(minLength: 0)
        }
        .onDisappear { confirmingReset = false }
        .disabled(model.resettingAccess)
        .overlay { if model.resettingAccess { ProgressView("권한 초기화 중") } }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }

    private func step(_ number: String, _ text: String) -> some View {
        HStack(spacing: 9) {
            Text(number).font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(accent).frame(width: 22, height: 22)
                .background(accent.opacity(0.12), in: Circle())
            Text(text).font(.system(size: 12, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func action(_ title: String, color: Color, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 40)
                .background(color, in: RoundedRectangle(cornerRadius: 11))
        }
    }
}
