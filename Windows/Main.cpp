#include <windows.h>
#include <windowsx.h>
#include <shellapi.h>
#include <algorithm>
#include <cstdlib>
#include <ctime>
#include "Audio.h"
#include "Keys.h"
#include "Panel.h"
#include "Settings.h"

namespace {
constexpr UINT TrayEvent = WM_APP + 1;
constexpr int Refresh = 1, Pulse = 2, Pattern = 3;
constexpr wchar_t ClassName[] = L"Pado.Keyboard.Desktop";
// Tray and settings menu items.
enum Command : UINT_PTR { OpenPanel = 1, ToggleSound, ToggleBackground, ResetSound, About, Quit };
const UINT taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
Panel panel;
Audio audio;
keys::Held held;
NOTIFYICONDATAW tray{};
float scale = 1;
int drag = -1;
enum class Preview { None, Keyboard, Click, Scroll };
Preview preview = Preview::None;
unsigned step = 0;
bool briefPreview = false;
bool registered = false, pointerRegistered = false;

void paint(HWND hwnd) {
    InvalidateRect(hwnd, nullptr, FALSE);
}
void cancelPreview(HWND hwnd) {
    KillTimer(hwnd, Pattern);
    preview = Preview::None;
    if (panel.pressedButton) {
        panel.pressedButton = 0;
        paint(hwnd);
    }
    step = 0;
}
void updateInput(HWND hwnd, bool wanted) {
    held.clear();
    auto configure = [&](USHORT usage, bool enable, bool &active) {
        if (enable) {
            RAWINPUTDEVICE device{1, usage, panel.background ? DWORD(RIDEV_INPUTSINK) : 0UL, hwnd};
            if (RegisterRawInputDevices(&device, 1, sizeof(device))) {
                active = true;
                return;
            }
        }
        if (active) {
            RAWINPUTDEVICE remove{1, usage, RIDEV_REMOVE, nullptr};
            RegisterRawInputDevices(&remove, 1, sizeof(remove));
            active = false;
        }
    };
    configure(6, wanted && panel.inputs.keyboard, registered);
    configure(2, wanted && panel.inputs.wantsPointer(), pointerRegistered);
    panel.listening = (registered || pointerRegistered) && (!panel.inputs.keyboard || registered) &&
                      (!panel.inputs.wantsPointer() || pointerRegistered);
}
void sync(HWND hwnd) {
    if (!panel.enabled) cancelPreview(hwnd);
    bool wanted = panel.enabled && (panel.background || IsWindowVisible(hwnd));
    updateInput(hwnd, wanted);
    audio.enable(wanted);
    panel.audioReady = audio.ready;
    wcscpy_s(tray.szTip, 128,
             !panel.enabled     ? L"Pado · 일시 정지"
             : panel.background ? L"Pado · 백그라운드 재생"
                                : L"Pado · 창에서만 재생");
    Shell_NotifyIconW(NIM_MODIFY, &tray);
    paint(hwnd);
}
void play(HWND hwnd, int key, bool up) {
    if (!panel.enabled || !audio.ready) return;
    auto random = []() { return float(std::rand()) / RAND_MAX; };
    pado_strike(audio.mixer, panel.bank, key, up, toLevels(panel.levels), 2 * random() - 1,
                random());
    if (!up && IsWindowVisible(hwnd)) {
        panel.pressed = true;
        SetTimer(hwnd, Pulse, 68, nullptr);
        paint(hwnd);
    }
}
void rawInput(HWND hwnd, HRAWINPUT handle) {
    if (!panel.enabled || (!panel.background && GetForegroundWindow() != hwnd)) return;
    RAWINPUT raw{};
    UINT size = sizeof(raw);
    if (GetRawInputData(handle, RID_INPUT, &raw, &size, sizeof(RAWINPUTHEADER)) == UINT(-1)) return;
    if (raw.header.dwType == RIM_TYPEMOUSE && pointerRegistered && audio.ready) {
        // Primary clicks on Pado controls should not double the sound of a preview.
        auto &mouse = raw.data.mouse;
        if (mouse.usButtonFlags & (RI_MOUSE_LEFT_BUTTON_DOWN | RI_MOUSE_LEFT_BUTTON_UP)) {
            DWORD point = GetMessagePos();
            if (WindowFromPoint({GET_X_LPARAM(point), GET_Y_LPARAM(point)}) == hwnd)
                mouse.usButtonFlags &= ~(RI_MOUSE_LEFT_BUTTON_DOWN | RI_MOUSE_LEFT_BUTTON_UP);
        }
        panel.inputs.play(audio.mixer, mouse, GetTickCount64());
        const auto flags = mouse.usButtonFlags;
        if (!flags || !panel.mouseTab || !IsWindowVisible(hwnd)) return;
        if (panel.inputs.click.enabled) {
            if (flags & (RI_MOUSE_LEFT_BUTTON_DOWN | RI_MOUSE_RIGHT_BUTTON_DOWN))
                panel.animatePointer(PadoPress, flags & RI_MOUSE_RIGHT_BUTTON_DOWN);
            if (flags & (RI_MOUSE_LEFT_BUTTON_UP | RI_MOUSE_RIGHT_BUTTON_UP))
                panel.animatePointer(PadoRelease, false);
        }
        if (panel.inputs.scroll.enabled && (flags & (RI_MOUSE_WHEEL | RI_MOUSE_HWHEEL)))
            panel.animatePointer(PadoScroll, false,
                                 static_cast<SHORT>(mouse.usButtonData) < 0 ? -1 : 1);
        paint(hwnd);
        return;
    }
    if (raw.header.dwType != RIM_TYPEKEYBOARD || !registered) return;
    const auto &k = raw.data.keyboard;
    if (k.VKey == 255 || (k.Flags & RI_KEY_E1)) return;
    bool up = (k.Flags & RI_KEY_BREAK) != 0;
    int key = held.transition(k.MakeCode, (k.Flags & RI_KEY_E0) != 0, up);
    if (key >= 0) play(hwnd, key, up);
}
void pattern(HWND hwnd) {
    KillTimer(hwnd, Pattern);
    if (preview == Preview::None || !audio.ready || !panel.enabled) {
        cancelPreview(hwnd);
        return;
    }
    PadoPreviewStep event;
    if (preview == Preview::Keyboard) {
        event = pado_key_preview(step++, briefPreview);
        play(hwnd, event.key, event.action == PadoRelease);
    } else {
        bool scroll = preview == Preview::Scroll;
        const auto &levels = panel.pointer(scroll);
        event = pado_pointer_preview(step++, scroll, levels.tone, briefPreview);
        levels.play(audio.mixer, event.action, false, event.distance, GetTickCount64());
        panel.animatePointer(event.action, false);
        paint(hwnd);
    }
    if (event.delay_ms)
        SetTimer(hwnd, Pattern, event.delay_ms, nullptr);
    else
        cancelPreview(hwnd);
}
void startPreview(HWND hwnd, Preview target, bool brief = false) {
    cancelPreview(hwnd);
    preview = target;
    briefPreview = brief;
    pattern(hwnd);
}
void choose(HWND hwnd, int index) {
    panel.bank = index;
    startPreview(hwnd, Preview::Keyboard);
    paint(hwnd);
    settings::save(panel);
}
void hide(HWND hwnd) {
    cancelPreview(hwnd);
    ShowWindow(hwnd, SW_HIDE);
    sync(hwnd);
}
void show(HWND hwnd) {
    ShowWindow(hwnd, SW_RESTORE);
    SetForegroundWindow(hwnd);
    sync(hwnd);
}
void toggle(HWND hwnd) {
    panel.enabled = !panel.enabled;
    sync(hwnd);
    settings::save(panel);
}
void menu(HWND hwnd) {
    HMENU popup = CreatePopupMenu();
    auto check = [&](Command id, const wchar_t *name, bool enabled) {
        AppendMenuW(popup, MF_STRING | (enabled ? MF_CHECKED : MF_UNCHECKED), id, name);
    };
    AppendMenuW(popup, MF_STRING, OpenPanel, L"Pado 열기");
    check(ToggleSound, L"전체 소리 켜기", panel.enabled);
    check(ToggleBackground, L"백그라운드에서 재생", panel.background);
    AppendMenuW(popup, MF_STRING, ResetSound, L"소리 설정 초기화");
    AppendMenuW(popup, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(popup, MF_STRING, About, L"정보 및 음원 출처");
    AppendMenuW(popup, MF_STRING, Quit, L"Pado 종료");
    POINT pt;
    GetCursorPos(&pt);
    SetForegroundWindow(hwnd);
    int choice =
        TrackPopupMenu(popup, TPM_RIGHTBUTTON | TPM_RETURNCMD, pt.x, pt.y, 0, hwnd, nullptr);
    DestroyMenu(popup);
    PostMessageW(hwnd, WM_NULL, 0, 0);
    switch (choice) {
    case OpenPanel: show(hwnd); return;
    case ToggleSound: toggle(hwnd); return;
    case ToggleBackground: panel.background = !panel.background; break;
    case ResetSound:
        cancelPreview(hwnd);
        panel.inputs = InputSounds{};
        panel.bank = PADO_DEFAULT_PRESET;
        fromLevels(pado_default_levels(), panel.levels);
        break;
    case About:
        MessageBoxW(hwnd,
                    L"백그라운드 재생 시 다른 앱에서도 선택한 키보드, 클릭, 스크롤 입력에 맞춰 "
                    L"소리를 냅니다. "
                    L"입력 내용을 저장하거나 전송하지 않습니다.\n\n"
                    L"Keyboard sounds from Mechvibes (https://mechvibes.com)\n"
                    L"© Hai Nguyen, CC BY 4.0\nhttps://creativecommons.org/licenses/by/4.0/\n"
                    L"원본 녹음을 편집하고 음량, 길이, 음색을 조절했습니다.",
                    L"Pado", MB_OK);
        return;
    case Quit: DestroyWindow(hwnd); return;
    default: return;
    }
    sync(hwnd);
    settings::save(panel);
}
void selectTab(HWND hwnd, bool mouse) {
    if (panel.mouseTab == mouse) return;
    cancelPreview(hwnd);
    if (drag >= 0) {
        drag = -1;
        ReleaseCapture();
        settings::save(panel);
    }
    panel.focus = -1;
    panel.mouseTab = mouse;
    paint(hwnd);
}
void slide(HWND hwnd, int x) {
    double fraction = std::clamp(
        double(x - layout::trackLeft) / (layout::trackRight - layout::trackLeft), 0., 1.);
    double level = !panel.mouseTab && drag == 0 ? pado_volume_at(fraction) : fraction;
    panel.level(drag) = int(std::round(level * 100));
    paint(hwnd);
}
void click(HWND hwnd, int x, int y) {
    using layout::Target;
    panel.focus = -1;
    layout::Hit hit = layout::hitTest(x, y, panel.mouseTab);
    switch (hit.target) {
    case Target::Drag:
        ReleaseCapture();
        SendMessageW(hwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0);
        break;
    case Target::Settings: menu(hwnd); break;
    case Target::Switch: toggle(hwnd); break;
    case Target::Hide: hide(hwnd); break;
    case Target::Tab: selectTab(hwnd, hit.index == 1); break;
    case Target::Keyboard:
        panel.inputs.keyboard = !panel.inputs.keyboard;
        cancelPreview(hwnd);
        sync(hwnd);
        settings::save(panel);
        break;
    case Target::MousePicture: startPreview(hwnd, Preview::Click, true); break;
    case Target::PointerSwitch: {
        auto &level = panel.pointer(hit.index);
        level.enabled = !level.enabled;
        cancelPreview(hwnd);
        sync(hwnd);
        settings::save(panel);
        break;
    }
    case Target::Tone: {
        int group = hit.index / PADO_TONE_COUNT;
        panel.pointer(group).tone = hit.index % PADO_TONE_COUNT;
        settings::save(panel);
        startPreview(hwnd, group ? Preview::Scroll : Preview::Click);
        paint(hwnd);
        break;
    }
    case Target::Preset: choose(hwnd, pado_display_order(hit.index)); break;
    case Target::Slider:
        cancelPreview(hwnd);
        drag = hit.index;
        SetCapture(hwnd);
        slide(hwnd, x);
        break;
    case Target::Status:
        if (!panel.enabled)
            toggle(hwnd);
        else
            menu(hwnd);
        break;
    case Target::Quit: DestroyWindow(hwnd); break;
    case Target::None: break;
    }
}
void keyCommand(HWND hwnd, WPARAM key) {
    if (key == VK_ESCAPE)
        hide(hwnd);
    else if (key == VK_TAB && (GetKeyState(VK_CONTROL) & 0x8000))
        selectTab(hwnd, !panel.mouseTab);
    else if (key == VK_TAB) {
        panel.focus = (panel.focus + 1) % layout::sliders;
        paint(hwnd);
    } else if (key == VK_RETURN && panel.focus >= 0)
        startPreview(hwnd, !panel.mouseTab   ? Preview::Keyboard
                           : panel.focus < 2 ? Preview::Click
                                             : Preview::Scroll);
    else if (panel.focus >= 0 && panel.focus < 4 && (key == VK_LEFT || key == VK_RIGHT)) {
        auto &level = panel.level(panel.focus);
        level = std::clamp(level + (key == VK_LEFT ? -1 : 1), 0,
                           !panel.mouseTab && panel.focus == 0 ? PADO_MAX_VOLUME_PERCENT : 100);
        settings::save(panel);
        paint(hwnd);
    } else if (key == VK_F10)
        menu(hwnd);
}
LRESULT CALLBACK procedure(HWND hwnd, UINT msg, WPARAM w, LPARAM l) {
    if (msg == taskbarCreated) {
        Shell_NotifyIconW(NIM_ADD, &tray);
        return 0;
    }
    switch (msg) {
    case WM_CREATE:
        tray.cbSize = sizeof(tray);
        tray.hWnd = hwnd;
        tray.uID = 1;
        tray.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
        tray.uCallbackMessage = TrayEvent;
        tray.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(1));
        wcscpy_s(tray.szTip, 128, L"Pado");
        Shell_NotifyIconW(NIM_ADD, &tray);
        SetTimer(hwnd, Refresh, 500, nullptr);
        return 0;
    case TrayEvent:
        if (l == WM_LBUTTONUP) {
            if (IsWindowVisible(hwnd))
                hide(hwnd);
            else
                show(hwnd);
        }
        if (l == WM_RBUTTONUP) menu(hwnd);
        return 0;
    case WM_INPUT:
        rawInput(hwnd, reinterpret_cast<HRAWINPUT>(l));
        break; // DefWindowProc releases foreground raw input
    case WM_KILLFOCUS:
        if (!panel.background) held.clear();
        break;
    case WM_POWERBROADCAST:
        if (w == PBT_APMRESUMEAUTOMATIC) {
            audio.enable(false);
            sync(hwnd);
        }
        return TRUE;
    case WM_TIMER:
        if (w == Pattern) pattern(hwnd);
        if (w == Pulse) {
            KillTimer(hwnd, Pulse);
            panel.pressed = false;
            paint(hwnd);
        }
        if (w == Refresh && panel.audioReady != audio.ready) {
            panel.audioReady = audio.ready;
            paint(hwnd);
        }
        return 0;
    case WM_KEYDOWN: keyCommand(hwnd, w); return 0;
    case WM_LBUTTONDOWN:
        click(hwnd, int(GET_X_LPARAM(l) / scale), int(GET_Y_LPARAM(l) / scale));
        return 0;
    case WM_MOUSEMOVE:
        if (drag >= 0) slide(hwnd, int(GET_X_LPARAM(l) / scale));
        return 0;
    case WM_LBUTTONUP:
        if (drag >= 0) {
            int row = drag;
            drag = -1;
            ReleaseCapture();
            settings::save(panel);
            startPreview(hwnd,
                         !panel.mouseTab ? Preview::Keyboard
                         : row < 2       ? Preview::Click
                                         : Preview::Scroll,
                         true);
        }
        return 0;
    case WM_CAPTURECHANGED: drag = -1; return 0;
    case WM_DPICHANGED: {
        scale = HIWORD(w) / 96.f;
        auto rect = reinterpret_cast<RECT *>(l);
        SetWindowPos(hwnd, nullptr, rect->left, rect->top, int(layout::width * scale),
                     int(layout::height * scale), SWP_NOZORDER | SWP_NOACTIVATE);
        return 0;
    }
    case WM_PAINT: {
        PAINTSTRUCT ps;
        HDC dc = BeginPaint(hwnd, &ps);
        RECT r;
        GetClientRect(hwnd, &r);
        Gdiplus::Bitmap image(r.right, r.bottom, PixelFormat32bppPARGB);
        {
            Gdiplus::Graphics graphics(&image);
            graphics.ScaleTransform(scale, scale);
            ui::draw(graphics, panel);
        }
        {
            Gdiplus::Graphics screen(dc);
            screen.DrawImage(&image, 0, 0, r.right, r.bottom);
        }
        EndPaint(hwnd, &ps);
        return 0;
    }
    case WM_ERASEBKGND: return 1;
    case WM_CLOSE: hide(hwnd); return 0;
    case WM_DESTROY:
        panel.enabled = false;
        sync(hwnd);
        Shell_NotifyIconW(NIM_DELETE, &tray);
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(hwnd, msg, w, l);
}

// Headless CI verifies the embedded banks, stereo rendering and panel layout.
int smoke() {
    // Register a hidden test window. No user event or message loop is needed.
    HWND hidden = CreateWindowExW(0, L"STATIC", L"", WS_POPUP, 0, 0, 1, 1, nullptr, nullptr,
                                  GetModuleHandleW(nullptr), nullptr);
    if (!hidden) return 8;
    auto sink = [&](USHORT usage) {
        RAWINPUTDEVICE list[8]{};
        UINT count = 8;
        UINT n = GetRegisteredRawInputDevices(list, &count, sizeof(*list));
        if (n != UINT(-1))
            for (UINT i = 0; i < n; i++)
                if (list[i].hwndTarget == hidden && list[i].usUsage == usage &&
                    (list[i].dwFlags & RIDEV_INPUTSINK))
                    return true;
        return false;
    };
    updateInput(hidden, true);
    bool defaults = sink(6) && sink(2) && panel.inputs.click.enabled &&
                    panel.inputs.scroll.enabled && panel.levels[0] == 100 &&
                    panel.levels[1] == 50 && panel.levels[2] == 50 && panel.levels[3] == 50 &&
                    panel.inputs.click.volume == 50 && panel.inputs.scroll.volume == 50 &&
                    panel.inputs.click.pitch == 50 && panel.inputs.scroll.pitch == 50;
    panel.inputs.click.enabled = panel.inputs.scroll.enabled = false;
    updateInput(hidden, true);
    bool keyboardOnly = sink(6) && !sink(2);
    panel.inputs.click.enabled = true;
    updateInput(hidden, true);
    bool both = sink(6) && sink(2);
    panel.inputs.keyboard = false;
    updateInput(hidden, true);
    bool pointerOnly = !sink(6) && sink(2);
    updateInput(hidden, false);
    bool stopped = !sink(6) && !sink(2);
    DestroyWindow(hidden);
    if (!defaults || !keyboardOnly || !both || !pointerOnly || !stopped || registered ||
        pointerRegistered)
        return 9;

    float l[2048], r[2048];
    RAWINPUT raw{};
    raw.header.dwType = RIM_TYPEMOUSE;
    raw.header.hDevice = reinterpret_cast<HANDLE>(1);
    auto audible = [&](USHORT flags) {
        pado_reset(audio.mixer);
        raw.data.mouse.usButtonFlags = flags;
        panel.inputs.play(audio.mixer, raw.data.mouse, 100);
        pado_render(audio.mixer, l, r, 2048);
        for (auto v : l)
            if (v != 0) return true;
        return false;
    };
    if (audible(0) || !audible(RI_MOUSE_LEFT_BUTTON_DOWN) || !audible(RI_MOUSE_RIGHT_BUTTON_UP))
        return 10;
    raw.data.mouse.usButtonData = static_cast<USHORT>(-WHEEL_DELTA);
    if (audible(RI_MOUSE_WHEEL)) return 11;
    panel.inputs.scroll.enabled = true;
    if (!audible(RI_MOUSE_WHEEL)) return 12;
    raw.header.hDevice = nullptr;
    if (!audible(RI_MOUSE_LEFT_BUTTON_DOWN) || !audible(RI_MOUSE_HWHEEL)) return 13;
    panel.inputs.click.volume = 0;
    if (audible(RI_MOUSE_RIGHT_BUTTON_DOWN)) return 14;
    if (panel.inputs.scroll.tone != PADO_SOFT || panel.inputs.click.tone != PADO_SOFT) return 15;
    panel.inputs = InputSounds{};
    for (unsigned b = 0; b < PADO_BANK_COUNT; b++) {
        pado_reset(audio.mixer);
        if (!pado_note(audio.mixer, b, 0, false, 1, .4f, .8f)) return 2;
        pado_render(audio.mixer, l, r, 2048);
        float left = 0, right = 0;
        for (int i = 0; i < 2048; i++) {
            left += l[i] * l[i];
            right += r[i] * r[i];
        }
        if (!(left > right && right > 0)) return 3;
    }
    Gdiplus::Bitmap image(layout::width * 2, layout::height * 2, PixelFormat32bppPARGB);
    {
        Gdiplus::Graphics g(&image);
        g.ScaleTransform(2, 2);
        panel.audioReady = panel.listening = true;
        ui::draw(g, panel);
    }
    const CLSID png = {0x557cf406, 0x1a04, 0x11d3, {0x9a, 0x73, 0, 0, 0xf8, 0x1e, 0xf3, 0x2e}};
    if (image.Save(L".build\\Windows.png", &png, nullptr) != Gdiplus::Ok) return 4;
    panel.mouseTab = true;
    panel.animatePointer(PadoPress, true);
    if (panel.pressedButton != 1) return 17;
    panel.animatePointer(PadoRelease, true);
    panel.animatePointer(PadoScroll, false, -1);
    if (panel.pressedButton || panel.wheelTick != 3) return 18;
    panel.animatePointer(PadoScroll, false);
    if (panel.wheelTick) return 19;
    {
        Gdiplus::Graphics g(&image);
        g.ScaleTransform(2, 2);
        ui::draw(g, panel);
    }
    return image.Save(L".build\\WindowsMouse.png", &png, nullptr) == Gdiplus::Ok ? 0 : 16;
}
int run(HINSTANCE instance, bool test) {
    if (!audio.load()) return 1;
    if (test) return smoke();
    if (HWND old = FindWindowW(ClassName, nullptr)) {
        ShowWindow(old, SW_RESTORE);
        SetForegroundWindow(old);
        return 0;
    }
    settings::load(panel);
    std::srand(static_cast<unsigned>(std::time(nullptr)));
    WNDCLASSW wc{};
    wc.lpfnWndProc = procedure;
    wc.hInstance = instance;
    wc.lpszClassName = ClassName;
    wc.hIcon = LoadIconW(instance, MAKEINTRESOURCEW(1));
    wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    wc.style = CS_DROPSHADOW;
    if (!RegisterClassW(&wc)) return 5;
    RECT area;
    SystemParametersInfoW(SPI_GETWORKAREA, 0, &area, 0);
    scale = std::min(GetDpiForSystem() / 96.f, (area.bottom - area.top - 16.f) / layout::height);
    int width = int(layout::width * scale), height = int(layout::height * scale);
    HWND hwnd = CreateWindowExW(WS_EX_TOOLWINDOW, ClassName, windowName, WS_POPUP,
                                area.right - width - 14, area.bottom - height - 10, width, height,
                                nullptr, nullptr, instance, nullptr);
    if (!hwnd) return 6;
    show(hwnd);
    MSG msg;
    while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    return 0;
}
} // namespace
int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR args, int) {
    Gdiplus::GdiplusStartupInput init;
    ULONG_PTR token;
    if (Gdiplus::GdiplusStartup(&token, &init, nullptr) != Gdiplus::Ok) return 7;
    int result = run(instance, wcscmp(args, L"--self-test") == 0);
    Gdiplus::GdiplusShutdown(token);
    return result;
}
