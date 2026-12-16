#pragma once
#include <windows.h>
#include <gdiplus.h>
#include <cmath>
#include <algorithm>
#include <cwchar>
#include "../Core/Mixer.h"

constexpr int Width = 384, Height = 662;
constexpr int trackLeft = 125, trackRight = 305, firstRow = 454, rowHeight = 37;
constexpr wchar_t windowName[] = L"Pado";
constexpr int displayOrder[] = {1, 4, 5, 6, 0, 2, 7, 3};
struct Panel {
    bool enabled = true, background = true;
    int bank = 6; // Hush
    int levels[4] = {40, 50, 48, 46};
    bool pressed = false, demo = false, audioReady = false, listening = false;
    int focus = -1;
};

namespace ui {
using namespace Gdiplus;
struct Theme {
    const wchar_t *name, *type;
    DWORD light, mid, dark;
};
constexpr Theme themes[] = {{L"Pebble", L"Topre Hybrid  ·  무접점", 0xcffff1, 0x8fe4d1, 0x24685e},
                            {L"Walnut", L"리니어  ·  MX Black PBT", 0xffe4c4, 0xffb77e, 0x944126},
                            {L"Linen", L"택타일  ·  MX Brown PBT", 0xfff4de, 0xf0daab, 0x916e3c},
                            {L"Glacier", L"클릭키  ·  MX Blue ABS", 0xdee6ff, 0xafbcff, 0x484f99},
                            {L"Velvet", L"리니어  ·  MX Red ABS", 0xffe1ee, 0xffacbf, 0x983d65},
                            {L"Bubble", L"리니어  ·  MX Black ABS", 0xf0ffc4, 0xb9df79, 0x4e742d},
                            {L"Hush", L"리니어  ·  MX Red 필터", 0xe6f3f5, 0xb1c9d4, 0x435b6c},
                            {L"Coral", L"택타일  ·  MX Brown ABS", 0xffdfc9, 0xff937b, 0x9c342c}};
constexpr const wchar_t *character[] = {L"Thocky", L"Thocky", L"Poppy",  L"Clicky",
                                        L"Creamy", L"Poppy",  L"Silent", L"Clacky"};
constexpr DWORD white = 0xf7f7fb, gray = 0xb0b3c1;
inline Color rgb(DWORD c) {
    return Color(0xff000000 | c);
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
    auto t = themes[id];
    auto state = g.Save();
    g.TranslateTransform(x, y);
    if (!small) g.RotateTransform(-10);
    g.ScaleTransform(s / 100, s / 100);
    box(g, -50, -30, 100, 84, 19, 0x101218, 0x0e1016);
    box(g, -50, -37, 100, 84, 19, t.mid, t.dark, t.mid);
    box(g, -48, -41, 96, 82, 19, t.light, t.mid);
    g.TranslateTransform(0, pressed ? 7.f : 0.f);
    box(g, -45, -47, 90, 77, 16, t.mid, t.light, t.light);
    box(g, -40, -42, 80, 67, 13, t.mid, t.light);
    if (small) {
        wchar_t label[] = {t.name[0], 0};
        text(g, label, -40, -40, 80, 58, 36, t.dark, true, StringAlignmentCenter);
    } else
        mark(g, 0, -9, 36, t.dark);
    g.Restore(state);
}
inline void draw(Graphics &g, const Panel &p) {
    g.SetPageUnit(UnitPixel);
    g.Clear(rgb(0x15161b));
    g.SetSmoothingMode(SmoothingModeAntiAlias);
    g.SetTextRenderingHint(TextRenderingHintAntiAliasGridFit);
    const auto &t = themes[p.bank];
    mark(g, 31, 29, 21, t.mid);
    text(g, L"Pado", 49, 10, 92, 36, 21, white, true);
    text(g, L"설정", 210, 10, 50, 36, 13, gray, true, StringAlignmentCenter);
    box(g, 274, 19, 38, 20, 10, p.enabled ? t.mid : 0x515462, p.enabled ? t.mid : 0x515462);
    SolidBrush whiteBrush(rgb(white)), tint(rgb(t.mid)), dark(rgb(0x17181d));
    g.FillEllipse(p.enabled ? &dark : &whiteBrush, p.enabled ? 294 : 277, 22, 14, 14);
    Pen line(rgb(gray), 1.6f);
    g.DrawLine(&line, 342, 29, 356, 29); // hide to tray
    box(g, 18, 57, 348, 196, 17, 0x252932, 0x13151b, 0x343942);
    for (int i = 0; i < 24; i++) {
        float v = i / 23.f;
        Pen wave(Color(static_cast<BYTE>(25 + 47 * v), GetRValue(t.mid >> 16), GetGValue(t.mid),
                       GetRValue(t.mid)),
                 .9f);
        GraphicsPath path;
        for (int j = 0; j < 344; j += 2) {
            auto at = [v](int n) { return 100 + v * 55 + 30 * std::cos(.023f * n + 2.85f * v); };
            path.AddLine(20.f + j, at(j), 22.f + j, at(j + 2));
        }
        g.DrawPath(&wave, &path);
    }
    cap(g, p.bank, 192, 126, 100, false, p.pressed);
    text(g, t.name, 34, 181, 220, 38, 24, white, true);
    wchar_t detail[96];
    swprintf(detail, 96, L"%ls  ·  %ls", t.type, character[p.bank]);
    text(g, detail, 35, 216, 261, 24, 12, gray);
    g.FillEllipse(&tint, 305, 191, 42, 42);
    Point triangle[] = {{321, 203}, {321, 221}, {336, 212}};
    if (p.demo)
        g.FillRectangle(&dark, 319, 205, 14, 14);
    else
        g.FillPolygon(&dark, triangle, 3);
    for (int tile = 0; tile < 8; tile++) {
        int i = displayOrder[tile], x = 18 + (tile % 4) * 89, y = 267 + (tile / 4) * 82;
        bool selected = i == p.bank;
        DWORD bg = selected ? 0x2c3138 : 0x202129;
        box(g, x, y, 81, 74, 12, bg, bg, selected ? t.mid : 0x2b2d34);
        cap(g, i, x + 40, y + 18, 25, true);
        text(g, themes[i].name, x, y + 32, 81, 19, 12, white, true, StringAlignmentCenter);
        text(g, character[i], x, y + 50, 81, 17, 11, selected ? t.mid : gray, false,
             StringAlignmentCenter);
    }
    const wchar_t *labels[] = {L"음량", L"음높이", L"키 뗄 때", L"좌우 폭"};
    for (int i = 0; i < 4; i++) {
        int y = firstRow + i * rowHeight;
        text(g, labels[i], 20, y - 15, 94, 30, 13, white, true);
        double position = i == 0 ? pado_volume_position(p.levels[i] * .01) : p.levels[i] * .01;
        int pos = trackLeft + int(std::round((trackRight - trackLeft) * position));
        int anchor = i == 1 ? (trackLeft + trackRight) / 2 : trackLeft;
        SolidBrush dim(rgb(0x40424d));
        g.FillRectangle(&dim, trackLeft, y - 2, trackRight - trackLeft, 4);
        g.FillRectangle(&tint, std::min(pos, anchor), y - 2, std::abs(pos - anchor), 4);
        if (i == 0) g.FillRectangle(&whiteBrush, (trackLeft + trackRight) / 2 - 1, y - 6, 2, 12);
        g.FillEllipse(&whiteBrush, pos - 7, y - 7, 14, 14);
        wchar_t value[24];
        if (i == 1)
            swprintf(value, 24, L"%+.1f", (p.levels[i] - 50) * .08);
        else
            swprintf(value, 24, L"%d%%", p.levels[i]);
        text(g, value, 313, y - 15, 53, 30, 13, gray, false, StringAlignmentFar);
    }
    Pen rule(rgb(0x333541), 1);
    g.DrawLine(&rule, 18, 597, 366, 597);
    const wchar_t *status = !p.enabled      ? L"일시 정지"
                            : !p.listening  ? L"키보드 연결 실패"
                            : !p.audioReady ? L"오디오 연결 중"
                            : p.background  ? L"백그라운드에서 재생 중"
                                            : L"Pado 창에서만 재생";
    g.FillEllipse(p.enabled && p.listening && p.audioReady ? &tint : &whiteBrush, 21, 626, 7, 7);
    text(g, status, 37, 611, 230, 36, 13, gray);
    text(g, L"종료", 302, 612, 60, 34, 13, gray, false, StringAlignmentCenter);
    if (p.focus >= 0) {
        Pen ring(rgb(t.mid), 1.5f);
        if (p.focus < 4)
            g.DrawRectangle(&ring, 17, firstRow + rowHeight * p.focus - 16, 350, 32);
        else
            g.DrawRectangle(&ring, 300, 186, 52, 52);
    }
}
} // namespace ui
