import SwiftUI

private struct PressStyle: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(enabled ? (configuration.isPressed ? 0.70 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .contentShape(Rectangle())
    }
}

private struct Dial: View {
    let symbol: String
    let title: String
    let color: Color
    @Binding var value: Double
    var bipolar = false
    var volume = false
    let ended: () -> Void
    private let range = PADO_PITCH_RANGE  // bipolar dials span -range...+range
    private var fraction: Double {
        if volume { return pado_volume_position(value) }
        return bipolar ? (value + range) / (2 * range) : value
    }
    private var number: String {
        bipolar ? String(format: "%+.1f", value) : "\(Int((value*100).rounded()))%"
    }
    private func change(_ position: Double) {
        let x = max(0, min(position, 1))
        let level = volume ? pado_volume_at(x) : x
        value = bipolar ? ((x * 2 - 1) * range * 10).rounded() / 10 : (level * 100).rounded() / 100
    }
    private func adjustVolume(_ step: Int) {
        let percent = Int((value * 100).rounded()) + step
        value = Double(max(0, min(Int(PADO_MAX_VOLUME_PERCENT), percent))) / 100
        ended()
    }
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium))
                .frame(width: 19).foregroundStyle(Color.quiet)
            Text(title).font(.system(size: 13, weight: .medium)).frame(width: 61, alignment: .leading)
            GeometryReader { geo in
                let width = max(1, geo.size.width - 12)
                let fill = CGFloat(fraction) * width
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.13)).frame(width: width, height: 4).offset(x: 6)
                    Capsule().fill(color)
                        .frame(width: bipolar ? abs(fill - width / 2) : fill, height: 4)
                        .offset(x: 6 + (bipolar ? min(fill, width / 2) : 0))
                    if volume {
                        Capsule().fill(Color.quiet).frame(width: 2, height: 12).offset(x: 5 + width / 2)
                    }
                    Circle().fill(.white).frame(width: 12, height: 12)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1).offset(x: fill)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { point in
                        change((point.location.x - 6) / width)
                    }.onEnded { _ in ended() })
            }.frame(height: 24)
            Text(number).font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.quiet).frame(width: 43, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title).accessibilityValue(number)
        .accessibilityAdjustableAction { direction in
            if volume {
                adjustVolume(direction == .increment ? 5 : -5)
                return
            }
            change(fraction + (direction == .increment ? 0.05 : -0.05))
            ended()
        }
    }
}

struct Panel: View {
    @ObservedObject var model: Studio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var sound: Preset { model.sound }
    var accent: Color { sound.accent }
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
    private var canActOnStatus: Bool {
        !model.prefs.enabled || (model.waitingForInput && model.page != .input)
    }
    private var status: String {
        if let problem = model.problem { return problem }
        if !model.prefs.enabled { return "소리 일시 정지" }
        if model.waitingForBluetooth { return "블루투스 출력 대기 중" }
        if !model.prefs.inputs.keyboard && model.prefs.inputs.pointerMask.isEmpty { return "입력 소리 모두 꺼짐" }
        if model.waitingForPointer { return "마우스 연결 확인 중" }
        if model.waitingForInput {
            if model.pointerGlobal { return "포인터만 재생 · 키보드 설정" }
            return model.hasInputAccess ? "입력 연결 확인" : "입력 모니터링 설정"
        }
        if model.global { return "모든 앱에서 재생 중" }
        return "Pado 안에서만 재생 중"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            switch model.page {
            case .instrument:
                tabs.padding(.bottom, 10)
                switch model.tab {
                case .keyboard: instrument
                case .mouse: pointerControls
                }
            case .settings: settings.frame(height: 500)
            case .input: InputSetup(model: model).frame(height: 500)
            }
            Spacer(minLength: 0)
            Divider().overlay(.white.opacity(0.04))
            footer
        }
        .padding(.horizontal, 18)
        .frame(width: 368, height: 628)
        .background(Color.ink)
        .foregroundStyle(Color.white)
        .buttonStyle(PressStyle())
        .tint(accent)
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            if model.page != .instrument {
                Button {
                    model.page = .instrument
                } label: {
                    Label(model.page == .settings ? "설정" : "입력 연결", systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                }.help("이전 탭으로 돌아가기")
            } else {
                WaveMark().stroke(accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .frame(width: 21, height: 18)
                Text(InputAccess.appName).font(.system(size: 20, weight: .bold, design: .rounded))
            }
            Spacer()
            Toggle("전체 소리", isOn: $model.prefs.enabled)
                .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.quiet).toggleStyle(.switch)
                .controlSize(.small).help("전체 소리 켜기 또는 끄기")
        }.frame(height: 57)
    }

    private func tab(_ tab: Studio.Tab, title: String, icon: String) -> some View {
        let selected = model.tab == tab
        return Button {
            model.tab = tab
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity).frame(height: 30)
                .foregroundStyle(selected ? Color.ink : Color.quiet)
                .background(selected ? accent : .clear, in: RoundedRectangle(cornerRadius: 8))
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var tabs: some View {
        HStack(spacing: 3) {
            tab(.keyboard, title: "키보드", icon: "keyboard")
            tab(.mouse, title: "마우스", icon: "computermouse")
        }.padding(3).background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 11))
    }

    private var instrument: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                SoundField(sound: sound)
                VStack {
                    Keycap(sound: sound, size: 59, pressed: model.pulse && !reduceMotion)
                        .rotationEffect(.degrees(-10))
                        .animation(.easeOut(duration: 0.07), value: model.pulse)
                        .padding(.top, 8)
                    Spacer()
                }.frame(maxWidth: .infinity)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sound.name).font(.system(size: 24, weight: .semibold, design: .rounded))
                        Text("\(sound.kind)  ·  \(sound.character)  ·  \(sound.source)").font(
                            .system(size: 12, weight: .medium)
                        )
                        .foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                }.padding(.horizontal, 17).padding(.bottom, 11)
            }
            .frame(height: 120)
            .overlay(alignment: .topTrailing) {
                Toggle("타건음", isOn: $model.prefs.inputs.keyboard)
                    .font(.system(size: 12, weight: .medium))
                    .toggleStyle(.switch).controlSize(.small).padding(12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(.white.opacity(0.08)))
            presetGrid.padding(.top, 10)
            VStack(spacing: 8) {
                Dial(
                    symbol: "speaker.wave.2.fill", title: "음량", color: accent, value: $model.prefs.volume,
                    volume: true, ended: model.tap
                )
                .help("가운데 표시가 100%입니다. 오른쪽으로 밀면 최대 400%까지 커집니다.")
                Dial(
                    symbol: "waveform", title: "음높이", color: accent, value: $model.prefs.pitch, bipolar: true,
                    ended: model.tap)
                Dial(
                    symbol: "arrow.up.to.line", title: "키 뗄 때", color: accent, value: $model.prefs.release,
                    ended: model.tap)
                Dial(
                    symbol: "hifispeaker.2", title: "좌우 폭", color: accent, value: $model.prefs.width,
                    ended: model.tap)
            }.padding(.top, 12)
        }
    }

    private var presetGrid: some View {
        VStack(spacing: 6) {
            ForEach(Array(stride(from: 0, to: Preset.displayOrder.count, by: 4)), id: \.self) { start in
                HStack(spacing: 8) {
                    ForEach(Preset.displayOrder[start..<min(start + 4, Preset.displayOrder.count)]) {
                        presetButton($0)
                    }
                }
            }
        }
    }

    private func presetButton(_ item: Preset) -> some View {
        let chosen = item == sound
        return Button {
            model.select(item)
        } label: {
            VStack(spacing: 1) {
                Keycap(sound: item, size: 21, mini: true)
                Text(item.name).font(.system(size: 12, weight: .semibold, design: .rounded))
                Text(item.character).font(.system(size: 10, weight: .medium))
                    .foregroundStyle(chosen ? accent : .quiet)
            }
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(
                chosen ? accent.opacity(0.09) : Color.white.opacity(0.04),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(chosen ? accent.opacity(0.8) : Color.white.opacity(0.035)))
        }.help(item.source + " · " + item.kind + " · " + item.character).accessibilityLabel(
            item.name + " " + item.character
        )
        .accessibilityHint("선택하고 3초간 미리 듣기").accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func option(_ title: String, _ state: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: state).labelsHidden()
        }
    }

    private func pointerCard(scroll: Bool, levels: Binding<PointerLevels>) -> some View {
        let title = scroll ? "스크롤" : "클릭"
        let tone = levels.wrappedValue.tone
        let color = Color(rgb: pado_pointer_preset(UInt32(tone), scroll)!.pointee.accent)
        let preview = { model.previewPointer(scroll: scroll, brief: true) }
        return VStack(spacing: 7) {
            HStack(spacing: 9) {
                Label(title, systemImage: scroll ? "arrow.up.arrow.down" : "cursorarrow.click")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Toggle(title + " 소리", isOn: levels.enabled).labelsHidden().toggleStyle(.switch)
                    .controlSize(.small)
            }
            HStack(spacing: 8) {
                ForEach(0..<Int(PADO_TONE_COUNT), id: \.self) { index in
                    let item = pado_pointer_preset(UInt32(index), scroll)!.pointee
                    let name = String(cString: item.name)
                    let highlight = Color(rgb: item.accent)
                    let selected = index == tone
                    Button {
                        levels.wrappedValue.tone = index
                        model.previewPointer(scroll: scroll)
                    } label: {
                        VStack(spacing: 4) {
                            Image(
                                systemName: [
                                    "cursorarrow.click", "leaf", "circle.dotted",
                                    scroll ? "wind" : "bubbles.and.sparkles",
                                ][index]
                            )
                            .font(.system(size: 18, weight: .medium)).frame(height: 23)
                            .foregroundStyle(highlight)
                            Text(name).font(.system(size: 12, weight: .semibold, design: .rounded))
                            Text(String(cString: item.character)).font(.system(size: 10, weight: .medium))
                                .foregroundStyle(selected ? highlight : .quiet)
                        }.frame(maxWidth: .infinity).frame(height: 72)
                            .background(
                                selected ? highlight.opacity(0.10) : Color.white.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(
                                        selected ? highlight.opacity(0.8) : Color.white.opacity(0.04)))
                    }.accessibilityLabel(title + " " + name)
                        .accessibilityHint(scroll ? "선택하고 3초간 미리 듣기" : "선택하고 클릭 세 번 미리 듣기")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Dial(
                symbol: "speaker.wave.2.fill", title: "음량", color: color, value: levels.volume, ended: preview
            )
            Dial(
                symbol: "waveform", title: "음높이", color: color, value: levels.pitch, bipolar: true,
                ended: preview)
        }
    }

    private var pointerControls: some View {
        let click = pado_pointer_preset(UInt32(model.prefs.inputs.click.tone), false)!.pointee
        let scroll = pado_pointer_preset(UInt32(model.prefs.inputs.scroll.tone), true)!.pointee
        return VStack(spacing: 10) {
            HStack(spacing: 19) {
                MouseIllustration(
                    shell: Color(rgb: click.accent), wheel: Color(rgb: scroll.accent),
                    pressed: model.pressedRight, tick: model.wheelTick)
                VStack(alignment: .leading, spacing: 5) {
                    Text("마우스 · 트랙패드").font(.system(size: 17, weight: .semibold))
                    HStack(spacing: 12) {
                        Text("클릭  \(String(cString: click.name))").foregroundStyle(Color(rgb: click.accent))
                        Text("스크롤  \(String(cString: scroll.name))").foregroundStyle(
                            Color(rgb: scroll.accent))
                    }.font(.system(size: 12, weight: .medium))
                }
                Spacer()
            }
            .padding(.horizontal, 25).frame(height: 84)
            .background { SoundField(sound: sound) }
            .clipShape(RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(.white.opacity(0.08)))
            .contentShape(Rectangle())
            .onTapGesture { model.previewPointer(scroll: false, brief: true) }
            pointerCard(scroll: false, levels: $model.prefs.inputs.click)
            Divider()
            pointerCard(scroll: true, levels: $model.prefs.inputs.scroll)
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 12) {
                option(
                    "백그라운드에서 재생",
                    Binding(
                        get: { model.prefs.everywhere },
                        set: model.setBackground))
                Text("다른 앱에서 타건음을 들으려면 입력 모니터링을 허용하세요. 클릭과 스크롤 소리는 별도로 동작합니다.")
                    .font(.system(size: 12)).foregroundStyle(Color.quiet).fixedSize(
                        horizontal: false, vertical: true)
                if model.waitingForInput {
                    Button("키보드 입력 모니터링 설정", action: model.showInputSetup).foregroundStyle(accent)
                }
            }.padding(15).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 6) {
                option(
                    "블루투스 출력에서만 재생",
                    Binding(
                        get: { model.prefs.bluetoothOnly == true }, set: { model.prefs.bluetoothOnly = $0 }))
                Text("Mac의 소리 출력이 블루투스 기기에서 다른 장치로 바뀌면 소리를 멈추고, 블루투스로 돌아오면 다시 재생합니다.")
                    .font(.system(size: 12)).foregroundStyle(Color.quiet).fixedSize(
                        horizontal: false, vertical: true)
            }
            option("로그인할 때 열기", Binding(get: { model.login }, set: model.setLogin))
            Divider()
            Button {
                model.prefs.resetLevels()
                model.prefs.selection = Preset.standard.id
            } label: {
                Label("소리 설정 초기화", systemImage: "arrow.counterclockwise")
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 6) {
                Text("Pado   \(version)").font(.system(size: 13, weight: .bold, design: .rounded))
                Button {
                    if let url = Bundle.main.url(forResource: "Credits", withExtension: "txt") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Text("Keyboard sounds from Mechvibes  ·  CC BY 4.0  ↗")
                        .font(.system(size: 12)).foregroundStyle(Color.quiet)
                }
            }.padding(.bottom, 9)
        }.font(.system(size: 13, weight: .medium)).toggleStyle(.switch).controlSize(.small)
    }

    private var statusLabel: some View {
        HStack(spacing: 7) {
            Circle().fill(model.global ? accent : Color.quiet)
                .frame(width: 6, height: 6).frame(width: 14)
            Text(status).lineLimit(1)
            if canActOnStatus {
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold))
            }
        }.font(.system(size: 12, weight: .semibold))
            .foregroundStyle(model.global ? accent : .white)
    }

    private var outputLabel: some View {
        let name = model.output?.name ?? "출력 장치 확인 중"
        return HStack(spacing: 7) {
            Image(systemName: model.output?.isBluetooth == true ? "headphones" : "speaker.wave.2.fill")
                .font(.system(size: 11)).frame(width: 14)
                .accessibilityHidden(true)
            Text("Mac 출력 · \(name)").lineLimit(1).truncationMode(.middle)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Color.quiet)
        .help("Mac 출력 · \(name)")
    }

    private func footerButton(
        _ title: String, symbol: String, active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 15, weight: .medium)).frame(height: 17)
                Text(title).font(.system(size: 11, weight: .medium))
            }
            .frame(width: 44, height: 44)
            .foregroundStyle(active ? accent : Color.quiet)
            .background(active ? accent.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 10))
        }.accessibilityLabel(title)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 5) {
                if canActOnStatus {
                    Button {
                        if !model.prefs.enabled { model.prefs.enabled = true } else { model.showInputSetup() }
                    } label: {
                        statusLabel
                    }
                } else {
                    statusLabel
                }
                outputLabel
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Divider().frame(height: 28)
            footerButton("설정", symbol: "gearshape", active: model.page == .settings) {
                model.page = model.page == .settings ? .instrument : .settings
            }.help(model.page == .settings ? "이전 탭으로 돌아가기" : "설정")
            footerButton("종료", symbol: "power") { NSApp.terminate(nil) }
                .help("Pado 종료").accessibilityLabel("Pado 종료")
        }.frame(height: 66)
    }
}
