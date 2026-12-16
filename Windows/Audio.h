#pragma once
#include <windows.h>
#include <atomic>
#include <thread>
extern "C" {
#include "../Core/Mixer.h"
}

class Audio {
    HANDLE quit = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    std::thread worker;
    void run();

  public:
    PadoMixer *const mixer = pado_create();
    std::atomic_bool ready{false};
    bool load();
    void enable(bool enabled);
    ~Audio();
};
