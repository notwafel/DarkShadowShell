#include "canvas.hpp"
#include <stdexcept>

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (std::string(__hyprland_api_get_hash()) != __hyprland_api_get_client_hash())
        throw std::runtime_error("hypr-canvas: Hyprland headers do not match the running compositor");

    PHANDLE = handle;

    g_pCanvas = std::make_unique<CCanvas>();
    g_pCanvas->installHooks();
    if (!g_pCanvas->ready()) {
        g_pCanvas.reset();
        throw std::runtime_error("hypr-canvas: required compositor hooks unavailable");
    }

    return {"rice-hypr-canvas", "Canvas zoom for DarkShadowShell", "DarkShadowShell contributors; Aaron", "0.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_pCanvas.reset();
}
