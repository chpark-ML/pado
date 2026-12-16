#include "Audio.h"
#include "Text.h"
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <wrl/client.h>
#include <algorithm>
#include <cwchar>

using Microsoft::WRL::ComPtr;

bool Audio::load() {
    if (!quit || !mixer) return false;
    HMODULE module = GetModuleHandleW(nullptr);
    for (unsigned i = 0; i < PADO_BANK_COUNT; ++i) {
        // build.py embeds Resources/<name>.bank under the upper-case preset name.
        std::wstring name = widen(pado_preset(i)->name);
        CharUpperBuffW(name.data(), static_cast<DWORD>(name.size()));
        HRSRC file = FindResourceW(module, name.c_str(), RT_RCDATA);
        if (!file) return false;
        HGLOBAL resource = LoadResource(module, file);
        if (!resource || !pado_load(mixer, i, static_cast<const uint8_t *>(LockResource(resource)),
                                    SizeofResource(module, file)))
            return false;
    }
    return true;
}

void Audio::enable(bool enabled) {
    if (enabled == worker.joinable()) return;
    if (enabled) {
        ResetEvent(quit);
        worker = std::thread(&Audio::run, this);
    } else {
        SetEvent(quit);
        worker.join();
        pado_reset(mixer);
    }
}

Audio::~Audio() {
    enable(false);
    pado_destroy(mixer);
    if (quit) CloseHandle(quit);
}

static bool currentDevice(IMMDeviceEnumerator *devices, IMMDevice *original) {
    ComPtr<IMMDevice> now;
    LPWSTR a = nullptr, b = nullptr;
    bool same = SUCCEEDED(devices->GetDefaultAudioEndpoint(eRender, eConsole, &now)) &&
                SUCCEEDED(original->GetId(&a)) && SUCCEEDED(now->GetId(&b)) && wcscmp(a, b) == 0;
    CoTaskMemFree(a);
    CoTaskMemFree(b);
    return same;
}

// Request a small supported shared period (target 4 ms at 48 kHz).
// Re-activate a fresh client if the driver needs the normal converter path.
static bool initialize(IMMDevice *device, ComPtr<IAudioClient> &client) {
    WAVEFORMATEX fmt{WAVE_FORMAT_IEEE_FLOAT, 2, 48000, 48000 * 8, 8, 32, 0};
    ComPtr<IAudioClient3> fast;
    if (SUCCEEDED(device->Activate(__uuidof(IAudioClient3), CLSCTX_ALL, nullptr,
                                   reinterpret_cast<void **>(fast.GetAddressOf())))) {
        UINT32 normal = 0, unit = 0, low = 0, high = 0;
        if (SUCCEEDED(fast->GetSharedModeEnginePeriod(&fmt, &normal, &unit, &low, &high)) && unit &&
            low && high >= low) {
            UINT32 period = std::max(low, ((192u + unit - 1) / unit) * unit);
            if (period <= high && period < normal &&
                SUCCEEDED(fast->InitializeSharedAudioStream(AUDCLNT_STREAMFLAGS_EVENTCALLBACK,
                                                            period, &fmt, nullptr))) {
                client = fast;
                return true;
            }
        }
    }
    fast.Reset();
    if (FAILED(device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                                reinterpret_cast<void **>(client.GetAddressOf()))))
        return false;
    constexpr DWORD flags = AUDCLNT_STREAMFLAGS_EVENTCALLBACK | AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM |
                            AUDCLNT_STREAMFLAGS_SRC_DEFAULT_QUALITY;
    return SUCCEEDED(client->Initialize(AUDCLNT_SHAREMODE_SHARED, flags, 0, 0, &fmt, nullptr));
}

static void stream(Audio &audio, HANDLE quit, HANDLE signal) {
    ComPtr<IMMDeviceEnumerator> devices;
    ComPtr<IMMDevice> device;
    ComPtr<IAudioClient> client;
    ComPtr<IAudioRenderClient> render;
    if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                IID_PPV_ARGS(&devices))) ||
        FAILED(devices->GetDefaultAudioEndpoint(eRender, eConsole, &device)) ||
        !initialize(device.Get(), client))
        return;

    UINT32 size = 0;
    if (FAILED(client->GetBufferSize(&size)) || FAILED(client->SetEventHandle(signal)) ||
        FAILED(client->GetService(IID_PPV_ARGS(&render))))
        return;
    BYTE *bytes = nullptr;
    if (FAILED(render->GetBuffer(size, &bytes)) ||
        FAILED(render->ReleaseBuffer(size, AUDCLNT_BUFFERFLAGS_SILENT)) || FAILED(client->Start()))
        return;
    audio.ready = true;
    HANDLE events[] = {quit, signal};
    ULONGLONG check = GetTickCount64() + 1500;
    float l[1024], r[1024];
    while (WaitForMultipleObjects(2, events, FALSE, 2000) == WAIT_OBJECT_0 + 1) {
        UINT32 padding;
        if (FAILED(client->GetCurrentPadding(&padding)) || padding > size) break;
        UINT32 count = size - padding;
        if (!count) continue;
        if (FAILED(render->GetBuffer(count, &bytes))) break;
        auto *out = reinterpret_cast<float *>(bytes);
        for (unsigned off = 0; off < count;) {
            unsigned n = std::min(1024u, count - off);
            pado_render(audio.mixer, l, r, n);
            for (unsigned i = 0; i < n; ++i) {
                *out++ = l[i];
                *out++ = r[i];
            }
            off += n;
        }
        if (FAILED(render->ReleaseBuffer(count, 0))) break;
        if (GetTickCount64() >= check) {
            if (!currentDevice(devices.Get(), device.Get())) break;
            check = GetTickCount64() + 1500;
        }
    }
    audio.ready = false;
    client->Stop();
}

void Audio::run() {
    if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED))) return;
    HANDLE signal = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    if (signal) {
        do {
            stream(*this, quit, signal);
            ResetEvent(signal);
        } while (WaitForSingleObject(quit, 400) == WAIT_TIMEOUT);
        CloseHandle(signal);
    }
    CoUninitialize();
}
