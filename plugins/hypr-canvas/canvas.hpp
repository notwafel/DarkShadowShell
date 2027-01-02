// Derived from aaronsb/hypr-canvas. See LICENSE.
#pragma once
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/helpers/signal/Signal.hpp>
#include <hyprland/src/plugins/HookSystem.hpp>
#include <chrono>
#include <memory>

class CCanvas {
  public:
    void installHooks();
    ~CCanvas();
    bool isTransformed(PHLMONITOR monitor) const;
    Vector2D offset(PHLMONITOR monitor) const;
    void applyZoom(double target);
    void advanceZoom(std::chrono::steady_clock::time_point now);

    double zoom = 1.0, targetZoom = 1.0;
    CFunctionHook *m_positionHook = nullptr,
                  *m_windowRenderHook = nullptr,
                  *m_shouldRenderHook = nullptr, *m_renderPassHook = nullptr,
                  *m_renderHook = nullptr;

  private:
    CHyprSignalListener m_wheelListener;
    double startZoom = 1.0;
    std::chrono::steady_clock::time_point zoomStart;
};

[[gnu::visibility("hidden")]] inline std::unique_ptr<CCanvas> g_pCanvas;
[[gnu::visibility("hidden")]] inline HANDLE PHANDLE = nullptr;
