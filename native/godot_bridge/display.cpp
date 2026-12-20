#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <dxgi1_4.h>

namespace {
using namespace godot;

class SunsetMonitor : public RefCounted {
    GDCLASS(SunsetMonitor, RefCounted)
    MONITORINFOEXW monitor{};
    DEVMODEW original{};
    DWORD temporary = 0;

    static bool read(const WCHAR *device, DWORD index, DEVMODEW &out) {
        out = {};
        out.dmSize = sizeof(out);
        return EnumDisplaySettingsExW(device, index, &out, 0);
    }
    static bool same_format(const DEVMODEW &a, const DEVMODEW &b) {
        return a.dmPelsWidth == b.dmPelsWidth && a.dmPelsHeight == b.dmPelsHeight &&
               a.dmBitsPerPel == b.dmBitsPerPel && a.dmDisplayOrientation == b.dmDisplayOrientation &&
               a.dmDisplayFlags == b.dmDisplayFlags;
    }
    static bool supported(const WCHAR *device, DEVMODEW &mode) {
        mode.dmFields = DM_DISPLAYFREQUENCY | DM_PELSWIDTH | DM_PELSHEIGHT | DM_BITSPERPEL;
        return ChangeDisplaySettingsExW(device, &mode, nullptr, CDS_TEST, nullptr) == DISP_CHANGE_SUCCESSFUL;
    }
    static bool change(const WCHAR *device, DEVMODEW mode) {
        return supported(device, mode) &&
               ChangeDisplaySettingsExW(device, &mode, nullptr, CDS_FULLSCREEN, nullptr) == DISP_CHANGE_SUCCESSFUL;
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("video_headroom", "device_name"), &SunsetMonitor::video_headroom);
        ClassDB::bind_method(D_METHOD("rates", "window"), &SunsetMonitor::rates);
        ClassDB::bind_method(D_METHOD("apply_rate", "window", "hz"), &SunsetMonitor::apply_rate);
        ClassDB::bind_method(D_METHOD("restore_rate"), &SunsetMonitor::restore_rate);
    }

public:
    // Query the rendering adapter, which may differ from the display adapter.
    int64_t video_headroom(const godot::String &device_name) const {
        IDXGIFactory1 *factory = nullptr;
        if (FAILED(CreateDXGIFactory1(IID_PPV_ARGS(&factory)))) return 0;
        int64_t remaining = 0;
        IDXGIAdapter1 *adapter = nullptr;
        for (UINT i = 0; SUCCEEDED(factory->EnumAdapters1(i, &adapter)); ++i) {
            DXGI_ADAPTER_DESC1 desc{};
            IDXGIAdapter3 *v3 = nullptr;
            if (SUCCEEDED(adapter->GetDesc1(&desc)) &&
                device_name.nocasecmp_to(godot::String(desc.Description)) == 0 &&
                SUCCEEDED(adapter->QueryInterface(IID_PPV_ARGS(&v3)))) {
                DXGI_QUERY_VIDEO_MEMORY_INFO info{};
                if (SUCCEEDED(v3->QueryVideoMemoryInfo(0, DXGI_MEMORY_SEGMENT_GROUP_LOCAL, &info)))
                    remaining = info.Budget > info.CurrentUsage ? int64_t(info.Budget - info.CurrentUsage) : 1;
                v3->Release();
            }
            adapter->Release();
            if (remaining) break;
        }
        factory->Release();
        return remaining;
    }

    // The first entry is the desktop default, even during a preview.
    Array rates(int64_t window) {
        Array result;
        MONITORINFOEXW info{};
        info.cbSize = sizeof(info);
        auto screen = MonitorFromWindow(reinterpret_cast<HWND>(window), MONITOR_DEFAULTTONULL);
        DEVMODEW desktop;
        if (!screen || !GetMonitorInfoW(screen, &info) || !read(info.szDevice, ENUM_CURRENT_SETTINGS, desktop))
            return result;
        if (temporary && !wcscmp(info.szDevice, monitor.szDevice)) desktop = original;
        if (desktop.dmDisplayFrequency < 2) return result;
        result.append(int(desktop.dmDisplayFrequency));
        DEVMODEW option;
        for (DWORD i = 0; read(info.szDevice, i, option); ++i) {
            int hz = int(option.dmDisplayFrequency);
            if (same_format(desktop, option) && hz >= 24 && !result.has(hz) &&
                supported(info.szDevice, option)) result.append(hz);
        }
        return result;
    }

    bool restore_rate() {
        if (!temporary) return true;
        DEVMODEW active;
        if (read(monitor.szDevice, ENUM_CURRENT_SETTINGS, active) && same_format(active, original) &&
            active.dmDisplayFrequency == temporary && !change(monitor.szDevice, original)) return false;
        temporary = 0;
        return true;
    }

    bool apply_rate(int64_t window, int hz) {
        if (!restore_rate()) return false;
        if (!hz) return true;
        auto screen = MonitorFromWindow(reinterpret_cast<HWND>(window), MONITOR_DEFAULTTONULL);
        monitor.cbSize = sizeof(monitor);
        if (!screen || !GetMonitorInfoW(screen, &monitor) ||
            !read(monitor.szDevice, ENUM_CURRENT_SETTINGS, original)) return false;
        if (original.dmDisplayFrequency == DWORD(hz)) return true;
        DEVMODEW option;
        for (DWORD i = 0; read(monitor.szDevice, i, option); ++i) {
            if (option.dmDisplayFrequency != DWORD(hz) || !same_format(original, option)) continue;
            if (!change(monitor.szDevice, option)) return false;
            temporary = DWORD(hz);
            DEVMODEW active;
            if (read(monitor.szDevice, ENUM_CURRENT_SETTINGS, active) && active.dmDisplayFrequency == temporary)
                return true;
            change(monitor.szDevice, original);
            temporary = 0;
            return false;
        }
        return false;
    }
    ~SunsetMonitor() override { restore_rate(); }
};
}
void register_sunset_monitor() { GDREGISTER_CLASS(SunsetMonitor); }
