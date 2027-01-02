// Derived from aaronsb/hypr-canvas. See LICENSE.
#include "canvas.hpp"

#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/pointer/PointerManager.hpp>
#include <hyprland/src/desktop/state/ViewState.hpp>
#include <hyprland/src/protocols/LayerShell.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/pass/RendererHintsPassElement.hpp>
#include <hyprland/src/render/pass/Pass.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#ifdef CANVAS_RENDER_CONTEXT
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/scene/SceneSelection.hpp>
#else
#include <hyprland/src/desktop/view/Window.hpp>
#endif
#include <algorithm>
#include <cmath>
#include <stdexcept>

using Pointer::CPointerManager;
using Render::CRenderPass;
using Render::IHyprRenderer;
using steady_tp = std::chrono::steady_clock::time_point;
using positionFn = Vector2D (*)(CPointerManager*);

static bool usable() {
    return !g_pSessionLockManager->isSessionLocked();
}

static void scheduleFrame(PHLMONITOR monitor) {
    if (monitor)
        g_pHyprRenderer->damageMonitor(monitor);
}

static void onMouseWheel(IPointer::SAxisEvent e, Event::SCallbackInfo& info) {
#ifdef CANVAS_RENDER_CONTEXT
    using enum Input::eKeyboardModifiers;
#endif
    constexpr auto zoomMods = HL_MODIFIER_META | HL_MODIFIER_CTRL;
    constexpr auto relevantMods = zoomMods | HL_MODIFIER_SHIFT | HL_MODIFIER_ALT;
    const auto mods = g_pInputManager->getModsFromAllKBs();
    if (info.cancelled || (mods & relevantMods) != zoomMods || !usable() ||
        e.axis != WL_POINTER_AXIS_VERTICAL_SCROLL)
        return;

    info.cancelled = true;
    const double steps = std::clamp(e.deltaDiscrete != 0 ? e.deltaDiscrete / 120.0 : e.delta / 15.0, -4.0, 4.0);
    if (steps == 0)
        return;

    const auto target = std::clamp(g_pCanvas->targetZoom * std::pow(1.06, -steps), 0.25, 1.0);
    if (target == g_pCanvas->targetZoom)
        return;
    g_pCanvas->applyZoom(target);
    for (const auto& monitor : State::monitorState()->monitors())
        scheduleFrame(monitor);
}

static Vector2D hkPosition(CPointerManager* self) {
    auto original = (positionFn)g_pCanvas->m_positionHook->m_original;
    Vector2D raw = original(self);

    if (!usable() || g_pCanvas->zoom == 1.0)
        return raw;
    const auto monitor = State::monitorState()->query().vec(raw).run();
    if (monitor && monitor->logicalBox().containsPoint(raw)) {
        const auto& hitTest = Desktop::viewState()->hitTest();
        Vector2D local;
        PHLLS layer;
        if (hitTest.layerPopupSurfaceAt(raw, monitor, &local, &layer) ||
            hitTest.layerSurfaceAt(raw, &monitor->m_layerSurfaceLayers[ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY], &local, &layer) ||
            hitTest.layerSurfaceAt(raw, &monitor->m_layerSurfaceLayers[ZWLR_LAYER_SHELL_V1_LAYER_TOP], &local, &layer))
            return raw;
        const auto mapped = monitor->m_position + g_pCanvas->offset(monitor) + (raw - monitor->m_position) / g_pCanvas->zoom;
        // shortcut: keep input on its output, revisit when hit-testing off-output canvas windows.
        return State::monitorState()->monitors().size() == 1 || monitor->logicalBox().containsPoint(mapped) ? mapped : raw;
    }
    return raw;
}

typedef bool (*shouldRenderFn)(IHyprRenderer*, PHLWINDOW, PHLMONITOR);

static bool hkShouldRenderWindow(IHyprRenderer* self, PHLWINDOW pWindow, PHLMONITOR pMonitor) {
    auto original = (shouldRenderFn)g_pCanvas->m_shouldRenderHook->m_original;

    // When zoomed out, render all windows — the zoom transform will place them correctly
    if (g_pCanvas && g_pCanvas->isTransformed(pMonitor) && pWindow &&
        Desktop::View::validMapped(pWindow) && !pWindow->isHidden() && pWindow->m_workspace == pMonitor->m_activeWorkspace)
        return true;

    return original(self, pWindow, pMonitor);
}

#ifdef CANVAS_RENDER_CONTEXT
using Render::CRenderContext;
using Render::eSceneMode;
using renderPassRenderFn = CRegion (*)(CRenderPass*, CRenderContext&, const CRegion&);
static CRegion hkRenderPassRender(CRenderPass* self, CRenderContext& ctx, const CRegion& damage) {
    auto original = [&](const CRegion& region) {
        return ((renderPassRenderFn)g_pCanvas->m_renderPassHook->m_original)(self, ctx, region);
    };
    const auto mon = ctx.m_data.pMonitor.lock();
    if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingCapture)
        return original(damage);
#else
using renderPassRenderFn = CRegion (*)(CRenderPass*, const CRegion&);
static CRegion hkRenderPassRender(CRenderPass* self, const CRegion& damage) {
    auto original = [&](const CRegion& region) {
        return ((renderPassRenderFn)g_pCanvas->m_renderPassHook->m_original)(self, region);
    };
    const auto mon = g_pHyprRenderer->m_renderData.pMonitor.lock();
#endif

    if (g_pCanvas->isTransformed(mon)) {
        const auto monSize = mon->m_transformedSize;
        CRegion expanded;
        expanded.add(damage);
        expanded.add(CBox{
            g_pCanvas->offset(mon).x * mon->m_scale, g_pCanvas->offset(mon).y * mon->m_scale,
            monSize.x / g_pCanvas->zoom, monSize.y / g_pCanvas->zoom
        });
        return original(expanded);
    }

    return original(damage);
}

// --- Render hook ---

#ifdef CANVAS_RENDER_CONTEXT
using renderAllClientsFn = void (*)(IHyprRenderer*, CRenderContext&, PHLMONITOR, PHLWORKSPACE, const steady_tp&, eSceneMode, const Vector2D&, const float&);
static void hkRenderAllClientsForWorkspace(IHyprRenderer* self, CRenderContext& ctx, PHLMONITOR pMonitor, PHLWORKSPACE pWorkspace,
                                           const steady_tp& now, eSceneMode mode, const Vector2D& translate, const float& scale) {
    auto original = [&](const Vector2D& position, const float& factor) {
        ((renderAllClientsFn)g_pCanvas->m_renderHook->m_original)(self, ctx, pMonitor, pWorkspace, now, mode, position, factor);
    };
    if (mode != eSceneMode::MONITOR || ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingCapture) {
        original(translate, scale);
        return;
    }
    auto& data = ctx.m_data;
#else
using renderAllClientsFn = void (*)(IHyprRenderer*, PHLMONITOR, PHLWORKSPACE, const steady_tp&, const Vector2D&, const float&);
static void hkRenderAllClientsForWorkspace(IHyprRenderer* self, PHLMONITOR pMonitor, PHLWORKSPACE pWorkspace,
                                           const steady_tp& now, const Vector2D& translate, const float& scale) {
    auto original = [&](const Vector2D& position, const float& factor) {
        ((renderAllClientsFn)g_pCanvas->m_renderHook->m_original)(self, pMonitor, pWorkspace, now, position, factor);
    };
    auto& data = self->m_renderData;
#endif

    if (usable() && pMonitor) {
        g_pCanvas->advanceZoom(now);
        if (g_pCanvas->zoom != g_pCanvas->targetZoom)
            scheduleFrame(pMonitor);
        if (g_pCanvas->isTransformed(pMonitor))
            data.noSimplify = true;
    }
    original(translate, scale);
}

#ifdef CANVAS_RENDER_CONTEXT
using windowRenderFn = void (*)(IHyprRenderer*, CRenderContext&, PHLWINDOW, PHLMONITOR, const Render::SWindowRenderPresentation&,
                                const steady_tp&, bool, Render::eRenderPassMode, bool, bool);
static void hkRenderWindow(IHyprRenderer* renderer, CRenderContext& ctx, PHLWINDOW window, PHLMONITOR monitor,
                           const Render::SWindowRenderPresentation& presentation, const steady_tp& now, bool decorate,
                           Render::eRenderPassMode mode, bool ignorePosition, bool standalone) {
    auto original = [&] {
        ((windowRenderFn)g_pCanvas->m_windowRenderHook->m_original)(renderer, ctx, window, monitor, presentation, now, decorate, mode, ignorePosition, standalone);
    };
    auto hint = [&](const Render::SRenderModifData& transform) {
        renderer->addPassElement(ctx, makeUnique<CRendererHintsPassElement>(CRendererHintsPassElement::SData{transform}));
    };
    if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingCapture) {
        original();
        return;
    }
#else
using windowRenderFn = void (*)(IHyprRenderer*, PHLWINDOW, PHLMONITOR, const steady_tp&, bool, Render::eRenderPassMode, bool, bool);
static void hkRenderWindow(IHyprRenderer* renderer, PHLWINDOW window, PHLMONITOR monitor, const steady_tp& now,
                           bool decorate, Render::eRenderPassMode mode, bool ignorePosition, bool standalone) {
    auto original = [&] {
        ((windowRenderFn)g_pCanvas->m_windowRenderHook->m_original)(renderer, window, monitor, now, decorate, mode, ignorePosition, standalone);
    };
    auto hint = [&](const Render::SRenderModifData& transform) {
        renderer->addPassElement(makeUnique<CRendererHintsPassElement>(CRendererHintsPassElement::SData{transform}));
    };
#endif
    if (!g_pCanvas->isTransformed(monitor) || ignorePosition || standalone) {
        original();
        return;
    }
    Render::SRenderModifData transform;
    transform.modifs.emplace_back(Render::SRenderModifData::RMOD_TYPE_TRANSLATE, g_pCanvas->offset(monitor) * -monitor->m_scale);
    transform.modifs.emplace_back(Render::SRenderModifData::RMOD_TYPE_SCALE, static_cast<float>(g_pCanvas->zoom));
    hint(transform);
    original();
    hint({});
}

static CFunctionHook* hook(const char* name, const char* qualified, void* dest, bool exact = false) {
    const auto matches = HyprlandAPI::findFunctionsByName(PHANDLE, name);
    void* address = nullptr;
    for (const auto& match : matches) {
        if (exact ? match.demangled != qualified : match.demangled.find(qualified) == std::string::npos)
            continue;
        if (address && address != match.address)
            throw std::runtime_error(std::string("hypr-canvas: ambiguous compositor symbol ") + qualified);
        address = match.address;
    }
    if (!address)
        throw std::runtime_error(std::string("hypr-canvas: compositor symbol unavailable: ") + qualified +
                                 (matches.empty() ? " (check the compositor build and nm/llvm-nm)" : ""));
    auto result = HyprlandAPI::createFunctionHook(PHANDLE, address, dest);
    if (result && result->hook())
        return result;
    if (result)
        HyprlandAPI::removeFunctionHook(PHANDLE, result);
    throw std::runtime_error(std::string("hypr-canvas: compositor refused hook ") + qualified);
}

void CCanvas::installHooks() {
    m_positionHook = hook("position", "CPointerManager::position()", (void*)&hkPosition);
    m_windowRenderHook = hook("renderWindow", "Render::IHyprRenderer::renderWindow(", (void*)&hkRenderWindow);
    m_shouldRenderHook = hook("shouldRenderWindow",
                              "Render::IHyprRenderer::shouldRenderWindow(Hyprutils::Memory::CSharedPointer<Desktop::View::CWindow>, "
                              "Hyprutils::Memory::CSharedPointer<Monitor::CMonitor>)",
                              (void*)&hkShouldRenderWindow, true);
    m_renderPassHook = hook("CRenderPass", "CRenderPass::render(", (void*)&hkRenderPassRender);
#ifdef CANVAS_RENDER_CONTEXT
    m_renderHook = hook("renderAllClientsForWorkspace", "Render::eSceneMode", (void*)&hkRenderAllClientsForWorkspace);
#else
    m_renderHook = hook("renderAllClientsForWorkspace", "IHyprRenderer::renderAllClientsForWorkspace(", (void*)&hkRenderAllClientsForWorkspace);
#endif
    m_wheelListener = Event::bus()->m_events.input.mouse.axis.listen(onMouseWheel);
}

CCanvas::~CCanvas() {
    for (auto item : {m_positionHook, m_windowRenderHook, m_shouldRenderHook, m_renderPassHook, m_renderHook})
        if (item)
            HyprlandAPI::removeFunctionHook(PHANDLE, item);
    if (zoom != 1.0)
        for (const auto& monitor : State::monitorState()->monitors())
            scheduleFrame(monitor);
}

bool CCanvas::isTransformed(PHLMONITOR monitor) const {
    return monitor && usable() && zoom != 1.0;
}

Vector2D CCanvas::offset(PHLMONITOR monitor) const {
    return monitor->m_size * (0.5 * (1.0 - 1.0 / zoom));
}

void CCanvas::applyZoom(double target) {
    startZoom = zoom;
    targetZoom = target;
    zoomStart = std::chrono::steady_clock::now();
}

void CCanvas::advanceZoom(steady_tp now) {
    if (zoom == targetZoom)
        return;
    const auto progress = std::clamp(std::chrono::duration<double>(now - zoomStart).count() / 0.14, 0.0, 1.0);
    const auto eased = progress * progress * (3 - 2 * progress);
    zoom = std::lerp(startZoom, targetZoom, eased);
}
