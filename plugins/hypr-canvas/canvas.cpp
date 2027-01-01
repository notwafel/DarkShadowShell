// Derived from aaronsb/hypr-canvas. See LICENSE.
#include "canvas.hpp"

#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/XWaylandManager.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/pointer/PointerManager.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/pass/ClearPassElement.hpp>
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

    auto rawPos = (positionFn)g_pCanvas->m_positionHook->m_original;
    const auto pointer = rawPos(Pointer::mgr().get());
    auto monitor = State::monitorState()->query().vec(pointer).run();
    if (!monitor)
        return;

    info.cancelled = true;
    const double steps = std::clamp(e.deltaDiscrete != 0 ? e.deltaDiscrete / 120.0 : e.delta / 15.0, -4.0, 4.0);
    if (steps == 0)
        return;

    g_pCanvas->selectMonitor(monitor);
    const auto target = std::clamp(g_pCanvas->targetZoom * std::pow(1.06, -steps), 0.25, 1.0);
    if (target == g_pCanvas->targetZoom)
        return;
    g_pCanvas->applyZoom(target, pointer - monitor->m_position);
    scheduleFrame(monitor);
}

static Vector2D hkPosition(CPointerManager* self) {
    auto original = (positionFn)g_pCanvas->m_positionHook->m_original;
    Vector2D raw = original(self);

    const auto monitor = g_pCanvas->zoomMonitor.lock();
    if (g_pCanvas->isTransformed(monitor) && monitor->logicalBox().containsPoint(raw)) {
        const auto mapped = monitor->m_position + g_pCanvas->screenToCanvas(raw - monitor->m_position);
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
            g_pCanvas->offset.x * mon->m_scale, g_pCanvas->offset.y * mon->m_scale,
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

    if (usable() && pMonitor && pMonitor == g_pCanvas->zoomMonitor.lock())
        g_pCanvas->advanceZoom(now);
    if (g_pCanvas->isTransformed(pMonitor)) {
        // Disable render pass simplification and expand damage/clip to full virtual viewport
        const auto monSize = pMonitor->m_transformedSize;
        CBox virtualViewport = {
            g_pCanvas->offset.x * pMonitor->m_scale, g_pCanvas->offset.y * pMonitor->m_scale,
            monSize.x / g_pCanvas->zoom, monSize.y / g_pCanvas->zoom
        };
        data.damage.add(virtualViewport);
        data.clipBox = {};  // no clip
        data.noSimplify = true;
        auto clear = makeUnique<CClearPassElement>(CClearPassElement::SClearData{{0.1, 0.1, 0.1, 1.0}});
#ifdef CANVAS_RENDER_CONTEXT
        self->addPassElement(ctx, std::move(clear));
#else
        self->m_renderPass.add(std::move(clear));
#endif

        // SRenderModifData applies translate then scale: (W + translate) * scale
        // We want (W - offset) * zoom, so translate = -offset
        Vector2D canvasTranslate = g_pCanvas->offset * -pMonitor->m_scale;
        float    canvasScale     = (float)g_pCanvas->zoom;
        original(canvasTranslate, canvasScale);
    } else {
        original(translate, scale);
    }
}

typedef void (*applyPositioningFn)(CXDGPopupResource*, const CBox&, const Vector2D&);

static void hkApplyPositioning(CXDGPopupResource* self, const CBox& availableBox, const Vector2D& t1coord) {
    auto original = (applyPositioningFn)g_pCanvas->m_popupPositionHook->m_original;

    if (State::monitorState()->monitors().size() == 1 &&
        g_pCanvas->isTransformed(g_pCanvas->zoomMonitor.lock())) {
        // Use a very large constraint box so popups aren't clamped
        CBox expanded = {-100000, -100000, 200000, 200000};
        original(self, expanded, t1coord);
        return;
    }

    original(self, availableBox, t1coord);
}

// --- XWayland coordinate hook ---
// XWayland apps use absolute X11 coords. waylandToXWaylandCoords maps via
// monitor positions. Canvas coords outside the monitor produce wrong mapping.
// Fix: convert canvas→physical before the mapping, so XWayland sees physical coords.

typedef Vector2D (*waylandToXWCoordFn)(CHyprXWaylandManager*, const Vector2D&);

static Vector2D hkWaylandToXWaylandCoords(CHyprXWaylandManager* self, const Vector2D& coord) {
    auto original = (waylandToXWCoordFn)g_pCanvas->m_waylandToXWCoordHook->m_original;

    if (State::monitorState()->monitors().size() == 1 &&
        g_pCanvas->isTransformed(g_pCanvas->zoomMonitor.lock())) {
        // coord is in canvas space — convert back to physical for XWayland mapping
        const auto origin = g_pCanvas->zoomMonitor.lock()->m_position;
        Vector2D physical = origin + g_pCanvas->canvasToScreen(coord - origin);
        return original(self, physical);
    }

    return original(self, coord);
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
    m_popupPositionHook = hook("applyPositioning", "CXDGPopupResource::applyPositioning(", (void*)&hkApplyPositioning);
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
    m_waylandToXWCoordHook = hook("waylandToXWaylandCoords", "waylandToXWaylandCoords(Hyprutils::Math::Vector2D const&)", (void*)&hkWaylandToXWaylandCoords);
    m_wheelListener = Event::bus()->m_events.input.mouse.axis.listen(onMouseWheel);
}

CCanvas::~CCanvas() {
    for (auto item : {m_positionHook, m_popupPositionHook,
                      m_shouldRenderHook, m_renderPassHook, m_renderHook, m_waylandToXWCoordHook})
        if (item)
            HyprlandAPI::removeFunctionHook(PHANDLE, item);
    if (zoom != 1.0)
        scheduleFrame(zoomMonitor.lock());
}

Vector2D CCanvas::screenToCanvas(const Vector2D& screen) const { return offset + screen / zoom; }
Vector2D CCanvas::canvasToScreen(const Vector2D& canvas) const { return (canvas - offset) * zoom; }

bool CCanvas::isTransformed(PHLMONITOR monitor) const {
    return monitor && monitor == zoomMonitor.lock() && usable() && zoom != 1.0;
}

void CCanvas::selectMonitor(PHLMONITOR monitor) {
    auto previous = zoomMonitor.lock();
    if (previous == monitor)
        return;
    if (zoom != 1.0)
        scheduleFrame(previous);
    zoomMonitor = monitor;
    zoom = targetZoom = 1.0;
    offset = {};
}

void CCanvas::applyZoom(double target, const Vector2D& pointer) {
    startZoom = zoom;
    fromOffset = offset;
    targetZoom = target;
    targetOffset = target == 1.0 ? Vector2D{} : screenToCanvas(pointer) - pointer / target;
    zoomStart = std::chrono::steady_clock::now();
}

void CCanvas::advanceZoom(steady_tp now) {
    if (zoom == targetZoom)
        return;
    const auto progress = std::clamp(std::chrono::duration<double>(now - zoomStart).count() / 0.14, 0.0, 1.0);
    const auto eased = progress * progress * (3 - 2 * progress);
    zoom = std::lerp(startZoom, targetZoom, eased);
    offset = fromOffset * (1 - eased) + targetOffset * eased;
    if (progress < 1)
        scheduleFrame(zoomMonitor.lock());
}
