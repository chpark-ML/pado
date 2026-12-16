#include <windows.h>
#include <windowsx.h>
#include <shellapi.h>
#include <algorithm>
#include <cstdlib>
#include <ctime>
#include "Audio.h"
#include "Keys.h"
#include "Panel.h"

namespace {
constexpr UINT TrayEvent = WM_APP + 1;
constexpr int Refresh = 1, Pulse = 2, Pattern = 3;
constexpr wchar_t ClassName[] = L"Pado.Keyboard.Desktop";
const UINT taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
const wchar_t settings[] = L"Software\\Pado\\Keyboard";
const wchar_t *levelNames[] = {L"Volume", L"Pitch", L"Release", L"Width"};
Panel panel;
Audio audio;
keys::Held held;
NOTIFYICONDATAW tray{};
float scale = 1;
int drag = -1, step = 0;
bool registered = false;

int readSetting(const wchar_t *name, int fallback, int maximum) {
    DWORD value = 0, size = sizeof(value);
    if (RegGetValueW(HKEY_CURRENT_USER, settings, name, RRF_RT_REG_DWORD, nullptr, &value, &size) !=
            ERROR_SUCCESS ||
        value > static_cast<DWORD>(maximum))
        return fallback;
    return static_cast<int>(value);
}
void loadSettings() {
    panel.bank = readSetting(L"Bank", panel.bank, PADO_BANK_COUNT - 1);
    panel.enabled = readSetting(L"Enabled", 1, 1);
    panel.background = readSetting(L"Background", 1, 1);
    for (int i = 0; i < 4; i++)
        panel.levels[i] =
            readSetting(levelNames[i], panel.levels[i], i == 0 ? PADO_MAX_VOLUME_PERCENT : 100);
}
void saveSettings() {
    HKEY key;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, settings, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) != ERROR_SUCCESS)
        return;
    auto put = [key](const wchar_t *name, DWORD v) {
        RegSetValueExW(key, name, 0, REG_DWORD, reinterpret_cast<const BYTE *>(&v), sizeof(v));
    };
    put(L"Bank", panel.bank);
    put(L"Enabled", panel.enabled);
    put(L"Background", panel.background);
    for (int i = 0; i < 4; i++)
        put(levelNames[i], panel.levels[i]);
    RegCloseKey(key);
}

void paint(HWND hwnd) {
    InvalidateRect(hwnd, nullptr, FALSE);
}
void cancelDemo(HWND hwnd) {
    KillTimer(hwnd, Pattern);
    panel.demo = false;
    step = 0;
}
void updateInput(HWND hwnd, bool wanted) {
    held.clear();
    if (wanted) {
        RAWINPUTDEVICE device{1, 6, panel.background ? DWORD(RIDEV_INPUTSINK) : 0UL, hwnd};
        registered = RegisterRawInputDevices(&device, 1, sizeof(device)) != FALSE;
        if (!registered) {
            RAWINPUTDEVICE remove{1, 6, RIDEV_REMOVE, nullptr};
            RegisterRawInputDevices(&remove, 1, sizeof(remove));
        }
    } else if (registered) {
        RAWINPUTDEVICE remove{1, 6, RIDEV_REMOVE, nullptr};
        RegisterRawInputDevices(&remove, 1, sizeof(remove));
        registered = false;
    }
    panel.listening = registered;
}
void sync(HWND hwnd) {
    if (!panel.enabled) cancelDemo(hwnd);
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
    constexpr float tuning[] = {.96f, .89f, 1.02f, 1.f, .92f, 1.05f, .92f, 1.09f};
    auto random = []() { return float(std::rand()) / RAND_MAX; };
    float pitch = (panel.levels[1] - 50) * .08f;
    float rate = tuning[panel.bank] * std::exp2(pitch / 12) * (.981f + .038f * random());
    float volume = panel.levels[0] * .01f * (up ? panel.levels[2] * .01f : 1.f);
    pado_note(audio.mixer, panel.bank, key, up, rate, volume * (.90f + .10f * random()),
              panel.levels[3] * .01f);
    if (!up && IsWindowVisible(hwnd)) {
        panel.pressed = true;
        SetTimer(hwnd, Pulse, 68, nullptr);
        paint(hwnd);
    }
}
void keyboard(HWND hwnd, HRAWINPUT handle) {
    if (!panel.enabled || !registered || (!panel.background && GetForegroundWindow() != hwnd))
        return;
    RAWINPUT raw{};
    UINT size = sizeof(raw);
    if (GetRawInputData(handle, RID_INPUT, &raw, &size, sizeof(RAWINPUTHEADER)) == UINT(-1) ||
        raw.header.dwType != RIM_TYPEKEYBOARD)
        return;
    const auto &k = raw.data.keyboard;
    if (k.VKey == 255 || (k.Flags & RI_KEY_E1)) return;
    bool up = (k.Flags & RI_KEY_BREAK) != 0;
    int key = held.transition(k.MakeCode, (k.Flags & RI_KEY_E0) != 0, up);
    if (key >= 0) play(hwnd, key, up);
}
void pattern(HWND hwnd) {
    constexpr int keys[] = {0, 3, 8, 40, 49, 34, 38, 37, 12, 36};
    constexpr int gaps[] = {58, 39, 74, 44, 140, 36, 55, 60, 38, 200};
    KillTimer(hwnd, Pattern);
    if (step >= 20 || !panel.demo) {
        cancelDemo(hwnd);
        paint(hwnd);
        return;
    }
    if (!audio.ready) {
        SetTimer(hwnd, Pattern, 80, nullptr);
        return;
    }
    bool up = step % 2;
    int i = step++ / 2;
    play(hwnd, keys[i], up);
    SetTimer(hwnd, Pattern, up ? gaps[i] : 66, nullptr);
}
void toggleDemo(HWND hwnd) {
    if (panel.demo)
        cancelDemo(hwnd);
    else {
        if (!panel.enabled) {
            panel.enabled = true;
            sync(hwnd);
            saveSettings();
        }
        panel.demo = true;
        pattern(hwnd);
    }
    paint(hwnd);
}
void choose(HWND hwnd, int index) {
    cancelDemo(hwnd);
    panel.bank = index;
    play(hwnd, 38, false);
    paint(hwnd);
    saveSettings();
}
void hide(HWND hwnd) {
    cancelDemo(hwnd);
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
    saveSettings();
}
void menu(HWND hwnd) {
    HMENU popup = CreatePopupMenu();
    auto check = [&](int id, const wchar_t *name, bool enabled) {
        AppendMenuW(popup, MF_STRING | (enabled ? MF_CHECKED : MF_UNCHECKED), id, name);
    };
    AppendMenuW(popup, MF_STRING, 1, L"Pado 열기");
    check(2, L"타건음 켜기", panel.enabled);
    check(3, L"백그라운드에서 재생", panel.background);
    AppendMenuW(popup, MF_STRING, 4, L"소리 설정 초기화");
    AppendMenuW(popup, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(popup, MF_STRING, 5, L"정보 및 음원 출처");
    AppendMenuW(popup, MF_STRING, 6, L"Pado 종료");
    POINT pt;
    GetCursorPos(&pt);
    SetForegroundWindow(hwnd);
    int choice =
        TrackPopupMenu(popup, TPM_RIGHTBUTTON | TPM_RETURNCMD, pt.x, pt.y, 0, hwnd, nullptr);
    DestroyMenu(popup);
    PostMessageW(hwnd, WM_NULL, 0, 0);
    switch (choice) {
    case 1: show(hwnd); return;
    case 2: toggle(hwnd); return;
    case 3: panel.background = !panel.background; break;
    case 4: {
        Panel defaults;
        panel.bank = defaults.bank;
        std::copy_n(defaults.levels, 4, panel.levels);
        break;
    }
    case 5:
        MessageBoxW(hwnd,
                    L"백그라운드 재생 시 다른 앱에서도 키 위치에 따라 소리를 냅니다. "
                    L"입력 내용을 저장하거나 전송하지 않습니다.\n\n"
                    L"Keyboard sounds from Mechvibes (https://mechvibes.com)\n"
                    L"© Hai Nguyen, CC BY 4.0\nhttps://creativecommons.org/licenses/by/4.0/\n"
                    L"원본 녹음을 편집하고 음량, 길이, 음색을 조절했습니다.",
                    L"Pado", MB_OK);
        return;
    case 6: DestroyWindow(hwnd); return;
    default: return;
    }
    sync(hwnd);
    saveSettings();
}
void slide(HWND hwnd, int x) {
    double fraction = std::clamp(double(x - trackLeft) / (trackRight - trackLeft), 0., 1.);
    double level = drag == 0 ? pado_volume_at(fraction) : fraction;
    panel.levels[drag] = int(std::round(level * 100));
    paint(hwnd);
}
void click(HWND hwnd, int x, int y) {
    panel.focus = -1;
    if (y < 54) {
        if (x >= 327)
            hide(hwnd);
        else if (x >= 265)
            toggle(hwnd);
        else if (x >= 204)
            menu(hwnd);
        else {
            ReleaseCapture();
            SendMessageW(hwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0);
        }
    } else if (y >= 57 && y <= 253 && x >= 18 && x <= 366)
        toggleDemo(hwnd);
    else if (y >= 267 && y <= 423 && x >= 18 && x <= 366)
        choose(hwnd, displayOrder[4 * ((y - 267) / 82) + (x - 18) / 89]);
    else if (y >= firstRow - 16 && y <= firstRow + rowHeight * 3 + 16 && x >= trackLeft - 10 &&
             x <= trackRight + 10) {
        drag = (y - firstRow + rowHeight / 2) / rowHeight;
        SetCapture(hwnd);
        slide(hwnd, x);
    } else if (y >= 602) {
        if (x >= 300)
            DestroyWindow(hwnd);
        else if (!panel.enabled)
            toggle(hwnd);
        else
            menu(hwnd);
    }
}
void keyCommand(HWND hwnd, WPARAM key) {
    if (key == VK_ESCAPE)
        hide(hwnd);
    else if (key == VK_TAB) {
        panel.focus = (panel.focus + 1) % 5;
        paint(hwnd);
    } else if (key == VK_RETURN && panel.focus == 4)
        toggleDemo(hwnd);
    else if (panel.focus >= 0 && panel.focus < 4 && (key == VK_LEFT || key == VK_RIGHT)) {
        auto &level = panel.levels[panel.focus];
        level = std::clamp(level + (key == VK_LEFT ? -1 : 1), 0,
                           panel.focus == 0 ? PADO_MAX_VOLUME_PERCENT : 100);
        saveSettings();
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
        keyboard(hwnd, reinterpret_cast<HRAWINPUT>(l));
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
            drag = -1;
            ReleaseCapture();
            saveSettings();
            play(hwnd, 38, false);
        }
        return 0;
    case WM_CAPTURECHANGED: drag = -1; return 0;
    case WM_DPICHANGED: {
        scale = HIWORD(w) / 96.f;
        auto rect = reinterpret_cast<RECT *>(l);
        SetWindowPos(hwnd, nullptr, rect->left, rect->top, int(Width * scale), int(Height * scale),
                     SWP_NOZORDER | SWP_NOACTIVATE);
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
    updateInput(hidden, panel.enabled && (panel.background || IsWindowVisible(hidden)));
    RAWINPUTDEVICE list[8]{};
    UINT count = 8;
    UINT n = GetRegisteredRawInputDevices(list, &count, sizeof(*list));
    bool sink = false;
    if (n != UINT(-1))
        for (UINT i = 0; i < n; i++)
            if (list[i].hwndTarget == hidden && list[i].usUsage == 6 &&
                (list[i].dwFlags & RIDEV_INPUTSINK))
                sink = true;
    updateInput(hidden, false);
    DestroyWindow(hidden);
    if (!sink || registered) return 9;
    float l[2048], r[2048];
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
    Gdiplus::Bitmap image(Width * 2, Height * 2, PixelFormat32bppPARGB);
    {
        Gdiplus::Graphics g(&image);
        g.ScaleTransform(2, 2);
        panel.audioReady = panel.listening = true;
        ui::draw(g, panel);
    }
    const CLSID png = {0x557cf406, 0x1a04, 0x11d3, {0x9a, 0x73, 0, 0, 0xf8, 0x1e, 0xf3, 0x2e}};
    return image.Save(L".build\\Windows.png", &png, nullptr) == Gdiplus::Ok ? 0 : 4;
}
int run(HINSTANCE instance, bool test) {
    if (!audio.load()) return 1;
    if (test) return smoke();
    if (HWND old = FindWindowW(ClassName, nullptr)) {
        ShowWindow(old, SW_RESTORE);
        SetForegroundWindow(old);
        return 0;
    }
    loadSettings();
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
    scale = std::min(GetDpiForSystem() / 96.f, (area.bottom - area.top - 16.f) / Height);
    int width = int(Width * scale), height = int(Height * scale);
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
