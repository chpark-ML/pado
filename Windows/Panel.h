#pragma once
#include <windows.h>
#include <gdiplus.h>
#include <cmath>
#include <algorithm>
#include <array>
#include <cwchar>
#include <string>
#include "../Core/Presets.h"
#include "Layout.h"
#include "Text.h"
#include "InputSounds.h"

constexpr wchar_t windowName[] = L"Pado";

// Slider values in the order volume, pitch, release, width. Volume is a percent gain
// (0...PADO_MAX_VOLUME_PERCENT); the others run 0...100, and pitch 50 is the original
// pitch with 0 and 100 at -/+PADO_PITCH_RANGE semitones.
inline PadoLevels toLevels(const int (&slider)[4]) {
    return {slider[0] / 100., (slider[1] - 50) / 50. * PADO_PITCH_RANGE, slider[2] / 100.,
            slider[3] / 100.};
}
inline void fromLevels(PadoLevels levels, int (&slider)[4]) {
    slider[0] = int(std::lround(levels.volume * 100));
    slider[1] = int(std::lround(50 + levels.pitch / PADO_PITCH_RANGE * 50));
    slider[2] = int(std::lround(levels.release * 100));
    slider[3] = int(std::lround(levels.width * 100));
}

struct Panel {
    InputSounds inputs;
    bool enabled = true, background = true, mouseTab = false;
    int bank = PADO_DEFAULT_PRESET;
    int levels[4];
    bool pressed = false, audioReady = false, listening = false;
    int focus = -1;
    int pressedButton = 0, wheelTick = 0;
    void animatePointer(PadoAction action, bool right, int direction = 1) {
        if (action == PadoScroll)
            wheelTick = (wheelTick + direction + 4) % 4;
        else
            pressedButton = action == PadoPress ? (right ? 1 : -1) : 0;
    }
    PointerLevels &pointer(int index) { return index ? inputs.scroll : inputs.click; }
    int &level(int index) {
        if (!mouseTab) return levels[index];
        auto &group = pointer(index / 2);
        return index % 2 ? group.pitch : group.volume;
    }
    Panel() { fromLevels(pado_default_levels(), levels); }
};

namespace ui {
using namespace Gdiplus;
// A preset's colors and text from the shared table, converted once for GDI+.
struct Theme {
    std::wstring name, kind, character, source;
    DWORD accent, shadow, highlight;
};
inline const Theme &theme(int index) {
    static const auto themes = [] {
        std::array<Theme, PADO_BANK_COUNT> all;
        for (unsigned i = 0; i < PADO_BANK_COUNT; i++) {
            const PadoPreset *p = pado_preset(i);
            all[i] = {widen(p->name), widen(p->kind), widen(p->character), widen(p->source),
                      p->accent,      p->shadow,      p->highlight};
        }
        return all;
    }();
    return themes[index];
}
constexpr DWORD white = 0xf7f7fb, gray = 0xb0b3c1;
inline Color rgb(DWORD c, BYTE alpha = 255) {
    return Color(alpha, BYTE(c >> 16), BYTE(c >> 8), BYTE(c));
}
inline void box(Graphics &g, float x, float y, float w, float h, float r, DWORD top, DWORD bottom,
                DWORD border = 0) {
    GraphicsPath path;
    float d = 2 * r;
    path.AddArc(x, y, d, d, 180, 90);
    path.AddArc(x + w - d, y, d, d, 270, 90);
    path.AddArc(x + w - d, y + h - d, d, d, 0, 90);
    path.AddArc(x, y + h - d, d, d, 90, 90);
    path.CloseFigure();
    LinearGradientBrush fill(PointF(x, y - 1), PointF(x, y + h + 1), rgb(top), rgb(bottom));
    g.FillPath(&fill, &path);
    if (border) {
        Pen line(rgb(border), 1);
        g.DrawPath(&line, &path);
    }
}
inline void text(Graphics &g, const wchar_t *str, float x, float y, float w, float h, float size,
                 DWORD c, bool bold = false, StringAlignment align = StringAlignmentNear) {
    Font font(L"Malgun Gothic", size, bold ? FontStyleBold : FontStyleRegular, UnitPixel);
    Font fallback(L"Segoe UI", size, bold ? FontStyleBold : FontStyleRegular, UnitPixel);
    StringFormat layout;
    layout.SetAlignment(align);
    layout.SetLineAlignment(StringAlignmentCenter);
    layout.SetFormatFlags(StringFormatFlagsNoWrap);
    SolidBrush ink(rgb(c));
    g.DrawString(str, -1, font.IsAvailable() ? &font : &fallback, RectF(x, y, w, h), &layout, &ink);
}
inline void mark(Graphics &g, float x, float y, float width, DWORD c) {
    Pen pen(rgb(c), width * .112f);
    pen.SetLineCap(LineCapRound, LineCapRound, DashCapRound);
    for (int i = -1; i <= 1; i++) {
        float v = y + i * width * .24f;
        g.DrawBezier(&pen, x - width * .5f, v, x - width * .1f, v - width * .42f, x + width * .1f,
                     v + width * .42f, x + width * .5f, v);
    }
}
inline void cap(Graphics &g, int id, float x, float y, float s, bool small, bool pressed = false) {
    const Theme &t = theme(id);
    auto state = g.Save();
    g.TranslateTransform(x, y);
    if (!small) g.RotateTransform(-10);
    g.ScaleTransform(s / 100, s / 100);
    box(g, -50, -30, 100, 84, 19, 0x101218, 0x0e1016);
    box(g, -50, -37, 100, 84, 19, t.accent, t.shadow, t.accent);
    box(g, -48, -41, 96, 82, 19, t.highlight, t.accent);
    g.TranslateTransform(0, pressed ? 7.f : 0.f);
    box(g, -45, -47, 90, 77, 16, t.accent, t.highlight, t.highlight);
    box(g, -40, -42, 80, 67, 13, t.accent, t.highlight);
    if (small) {
        wchar_t label[] = {t.name[0], 0};
        text(g, label, -40, -40, 80, 58, 36, t.shadow, true, StringAlignmentCenter);
    } else
        mark(g, 0, -9, 36, t.shadow);
    g.Restore(state);
}
inline void toggleSwitch(Graphics &g, int x, int y, bool on, DWORD accent) {
    DWORD fill = on ? accent : 0x515462;
    box(g, x, y, 38, 20, 10, fill, fill);
    SolidBrush knob(rgb(on ? 0x17181d : white));
    g.FillEllipse(&knob, x + (on ? 21 : 3), y + 3, 14, 14);
}

inline void mousePicture(Graphics &g, const Panel &p) {
    using namespace layout;
    const auto &click = *pado_pointer_preset(p.inputs.click.tone, false);
    const auto &scroll = *pado_pointer_preset(p.inputs.scroll.tone, true);
    box(g, left, heroTop, right - left, mouseBottom - heroTop, 17, 0x262d39, 0x15161b, 0x343942);
    for (int i = 0; i < 16; ++i) {
        Pen line(rgb(theme(p.bank).accent, 32), .8f);
        g.DrawBezier(&line, 20, 147 + i * 2, 135, 64 + i * 3, 220, 223 - i, 364, 128 + i * 3);
    }
    auto state = g.Save();
    g.TranslateTransform(66, 148);
    g.RotateTransform(-11.f + 4 * p.pressedButton);
    box(g, -20, -27, 40, 60, 20, click.accent, 0x42424b);
    box(g, -20, -30, 40, 60, 20, click.accent, 0xfff7f3);
    for (int side : {-1, 1}) {
        bool down = p.pressedButton == side;
        auto region = g.Save();
        g.SetClip(Rect(side < 0 ? -20 : 1, -30, 19, 29));
        box(g, -20, down ? -27 : -30, 40, 56, 20, down ? 0x777888 : white, click.accent);
        g.Restore(region);
    }
    Pen seam(rgb(0x282935), 1.3f);
    g.DrawLine(&seam, 0, -30, 0, -2);
    box(g, -5, -21, 10, 20, 5, 0x17181d, 0x252737);
    box(g, -3, -19, 6, 16, 3, scroll.accent, scroll.accent);
    for (int y = -18 + p.wheelTick; y < -3; y += 4)
        g.DrawLine(&seam, -3, y, 3, y);
    mark(g, 0, 14, 15, 0x414351);
    g.Restore(state);
    text(g, L"마우스 · 트랙패드", 108, 123, 230, 28, 17, white, true);
    text(g, (L"클릭  " + widen(click.name)).c_str(), 108, 151, 94, 22, 12, click.accent, true);
    text(g, (L"스크롤  " + widen(scroll.name)).c_str(), 204, 151, 144, 22, 12, scroll.accent, true);
}

inline void drawPointer(Graphics &g, const Panel &p) {
    using namespace layout;
    SolidBrush dim(rgb(0x40424d)), knob(rgb(white));
    mousePicture(g, p);
    for (int i = 0; i < 2; i++) {
        const auto &levels = i ? p.inputs.scroll : p.inputs.click;
        int top = pointerTop + i * cardStep;
        DWORD accent = pado_pointer_preset(levels.tone, i != 0)->accent;
        SolidBrush tint(rgb(accent));
        text(g, i ? L"스크롤" : L"클릭", left, top, 78, 32, 16, white, true);
        toggleSwitch(g, right - 38, top + 6, levels.enabled, accent);
        for (int j = 0; j < PADO_TONE_COUNT; j++) {
            int x = left + j * tileStepX, y = top + tonesTop;
            const auto &tone = *pado_pointer_preset(j, i != 0);
            bool chosen = j == levels.tone;
            DWORD bg = chosen ? 0x2c3138 : 0x202129;
            box(g, x, y, tileWidth, tileHeight, 12, bg, bg, chosen ? accent : 0x2b2d34);
            mark(g, x + 40, y + 18, 21, tone.accent);
            text(g, widen(tone.name).c_str(), x, y + 31, tileWidth, 20, 13, white, true,
                 StringAlignmentCenter);
            text(g, widen(tone.character).c_str(), x, y + 51, tileWidth, 17, 11,
                 chosen ? accent : gray, false, StringAlignmentCenter);
        }
        for (int j = 0; j < 2; j++) {
            int y = pointerRow(2 * i + j);
            text(g, j ? L"음높이" : L"음량", left, y - 15, 90, 30, 13, white, true);
            int w = trackRight - trackLeft;
            int pos = trackLeft + int(std::round(w * (j ? levels.pitch : levels.volume) * .01));
            int base = j ? (trackLeft + trackRight) / 2 : trackLeft;
            g.FillRectangle(&dim, trackLeft, y - 2, w, 4);
            g.FillRectangle(&tint, std::min(base, pos), y - 2, std::abs(pos - base), 4);
            g.FillEllipse(&knob, pos - 7, y - 7, 14, 14);
            wchar_t label[16];
            if (j)
                swprintf(label, 16, L"%+.1f", levels.semitones());
            else
                swprintf(label, 16, L"%d%%", levels.volume);
            text(g, label, 313, y - 15, 53, 30, 13, gray, false, StringAlignmentFar);
        }
    }
}

inline void draw(Graphics &g, const Panel &p) {
    using namespace layout;
    g.SetPageUnit(UnitPixel);
    g.Clear(rgb(0x15161b));
    g.SetSmoothingMode(SmoothingModeAntiAlias);
    g.SetTextRenderingHint(TextRenderingHintAntiAliasGridFit);
    const Theme &t = theme(p.bank);
    mark(g, 31, 29, 21, t.accent);
    text(g, L"Pado", 49, 10, 92, 36, 21, white, true);
    text(g, L"설정", settingsX, 10, 50, 36, 13, gray, true, StringAlignmentCenter);
    text(g, L"전체 소리", 192, 10, 81, 36, 12, gray, false, StringAlignmentCenter);
    toggleSwitch(g, switchX, 19, p.enabled, t.accent);
    SolidBrush whiteBrush(rgb(white)), tint(rgb(t.accent));
    Pen line(rgb(gray), 1.6f);
    g.DrawLine(&line, hideX, 29, hideX + 14, 29); // hide to tray
    box(g, left, tabsTop, right - left, tabsHeight, 11, 0x26272e, 0x26272e);
    for (int i = 0; i < 2; i++) {
        bool selected = p.mouseTab == (i == 1);
        int x = left + tabWidth * i;
        if (selected)
            box(g, x + 3, tabsTop + 3, tabWidth - 6, tabsHeight - 6, 8, t.accent, t.accent);
        text(g, i ? L"마우스" : L"키보드", x, tabsTop, tabWidth, tabsHeight, 14,
             selected ? 0x15161b : gray, true, StringAlignmentCenter);
    }
    if (p.mouseTab) {
        drawPointer(g, p);
    } else {
        box(g, left, heroTop, right - left, heroBottom - heroTop, 17, 0x252932, 0x13151b, 0x343942);
        for (int i = 0; i < 24; i++) {
            float v = i / 23.f;
            Pen wave(rgb(t.accent, static_cast<BYTE>(25 + 47 * v)), .9f);
            GraphicsPath path;
            for (int j = 0; j < 344; j += 2) {
                auto at = [v](int n) {
                    return 138 + v * 37 + 23 * std::cos(.023f * n + 2.85f * v);
                };
                path.AddLine(20.f + j, at(j), 22.f + j, at(j + 2));
            }
            g.DrawPath(&wave, &path);
        }
        cap(g, p.bank, 192, 145, 61, false, p.pressed);
        text(g, L"타건음", 261, heroTop + 8, 52, 30, 12, white, true, StringAlignmentCenter);
        toggleSwitch(g, 314, heroTop + 13, p.inputs.keyboard, t.accent);
        text(g, t.name.c_str(), 34, 164, 220, 38, 24, white, true);
        std::wstring detail = t.kind + L"  ·  " + t.character + L"  ·  " + t.source;
        text(g, detail.c_str(), 35, 198, 310, 24, 12, gray);
        for (unsigned tile = 0; tile < PADO_BANK_COUNT; tile++) {
            int i = pado_display_order(tile);
            int x = left + (tile % columns) * tileStepX, y = gridTop + (tile / columns) * tileStepY;
            bool selected = i == p.bank;
            DWORD bg = selected ? 0x2c3138 : 0x202129;
            box(g, x, y, tileWidth, keyHeight, 12, bg, bg, selected ? t.accent : 0x2b2d34);
            cap(g, i, x + 40, y + 14, 21, true);
            text(g, theme(i).name.c_str(), x, y + 23, tileWidth, 17, 12, white, true,
                 StringAlignmentCenter);
            text(g, theme(i).character.c_str(), x, y + 39, tileWidth, 16, 11,
                 selected ? t.accent : gray, false, StringAlignmentCenter);
        }
        const wchar_t *labels[] = {L"음량", L"음높이", L"키 뗄 때", L"좌우 폭"};
        for (int i = 0; i < sliders; i++) {
            int y = firstRow + i * rowHeight;
            text(g, labels[i], 20, y - 15, 94, 30, 13, white, true);
            double position = i == 0 ? pado_volume_position(p.levels[i] * .01) : p.levels[i] * .01;
            int pos = trackLeft + int(std::round((trackRight - trackLeft) * position));
            int anchor = i == 1 ? (trackLeft + trackRight) / 2 : trackLeft;
            SolidBrush dim(rgb(0x40424d));
            g.FillRectangle(&dim, trackLeft, y - 2, trackRight - trackLeft, 4);
            g.FillRectangle(&tint, std::min(pos, anchor), y - 2, std::abs(pos - anchor), 4);
            if (i == 0)
                g.FillRectangle(&whiteBrush, (trackLeft + trackRight) / 2 - 1, y - 6, 2, 12);
            g.FillEllipse(&whiteBrush, pos - 7, y - 7, 14, 14);
            wchar_t value[24];
            if (i == 1)
                swprintf(value, 24, L"%+.1f", toLevels(p.levels).pitch);
            else
                swprintf(value, 24, L"%d%%", p.levels[i]);
            text(g, value, 313, y - 15, 53, 30, 13, gray, false, StringAlignmentFar);
        }
    }
    Pen rule(rgb(0x333541), 1);
    g.DrawLine(&rule, left, footerRule, right, footerRule);
    const wchar_t *status = !p.enabled ? L"일시 정지"
                            : !p.inputs.keyboard && !p.inputs.wantsPointer()
                                ? L"입력 소리 모두 꺼짐"
                            : !p.listening  ? L"입력 연결 실패"
                            : !p.audioReady ? L"오디오 연결 중"
                            : p.background  ? L"백그라운드에서 재생 중"
                                            : L"Pado 창에서만 재생";
    g.FillEllipse(p.enabled && p.listening && p.audioReady ? &tint : &whiteBrush, 21, 626, 7, 7);
    text(g, status, 37, 611, 230, 36, 13, gray);
    text(g, L"종료", quitX, 612, 60, 34, 13, gray, false, StringAlignmentCenter);
    if (p.focus >= 0) {
        Pen ring(rgb(t.accent), 1.5f);
        if (p.mouseTab)
            g.DrawRectangle(&ring, 28, pointerRow(p.focus) - 16, 328, 32);
        else
            g.DrawRectangle(&ring, 17, firstRow + rowHeight * p.focus - 16, 350, 32);
    }
}
} // namespace ui
