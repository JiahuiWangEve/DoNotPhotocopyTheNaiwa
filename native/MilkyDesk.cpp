// Milkyfrog's unprivileged Win32 integration. No network, input hooks or services.
// Invocation: MilkyDesk.exe <decimal window handle> <save directory>
//          or MilkyDesk.exe copy <absolute PNG path>
//          or MilkyDesk.exe startup <status|enable|disable|update>
#define NOMINMAX
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <exdisp.h>
#include <shlguid.h>
#include <wincodec.h>
#include <process.h>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <string>
#include <vector>

namespace {
using std::wstring;

// Clipboard clients may prefer original PNG, a 32-bit DIB with alpha, or an
// opaque legacy DIB. Publish all three from the same immutable PNG bytes.
struct Memory {
    HGLOBAL handle = nullptr;
    ~Memory() { if (handle) GlobalFree(handle); }
    BYTE* allocate(size_t bytes) {
        handle = GlobalAlloc(GMEM_MOVEABLE | GMEM_ZEROINIT, bytes);
        return handle ? static_cast<BYTE*>(GlobalLock(handle)) : nullptr;
    }
    void unlock() { if (handle) GlobalUnlock(handle); }
    bool publish(UINT format) {
        if (!format || !handle || !SetClipboardData(format, handle)) return false;
        handle = nullptr; // Ownership transferred to Windows.
        return true;
    }
};

template<typename T> struct Com {
    T* p = nullptr;
    T* operator->() const { return p; }
    ~Com() { if (p) p->Release(); }
};

// A visible, per-user Startup shortcut. The helper only targets its own
// sibling Milkyfrog.exe, never a command string supplied by a caller.
// These return values mirror Startup in panel.gd.
enum Startup { Off = 40, On, Moved, Failed, Conflict };
constexpr wchar_t startup_label[] = L"Milkyfrog · 请勿复印奶蛙";

Startup startup_status(const wstring& shortcut, const wstring& exe) {
    const DWORD attr = GetFileAttributesW(shortcut.c_str());
    if (attr == INVALID_FILE_ATTRIBUTES) {
        DWORD err = GetLastError();
        return err == ERROR_FILE_NOT_FOUND || err == ERROR_PATH_NOT_FOUND ? Off : Failed;
    }
    if (attr & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) return Conflict;
    Com<IShellLinkW> link;
    Com<IPersistFile> file;
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&link.p))) ||
        FAILED(link->QueryInterface(IID_PPV_ARGS(&file.p))) ||
        FAILED(file->Load(shortcut.c_str(), STGM_READ))) return Failed;
    // Never replace or remove another shortcut that happens to share the name.
    wchar_t label[MAX_PATH]{}, args[MAX_PATH]{}, target[MAX_PATH]{};
    if (FAILED(link->GetDescription(label, MAX_PATH)) || lstrcmpW(label, startup_label) ||
        FAILED(link->GetArguments(args, MAX_PATH)) || args[0]) return Conflict;
    if (FAILED(link->GetPath(target, MAX_PATH, nullptr, SLGP_RAWPATH))) return Failed;
    return !lstrcmpiW(target, exe.c_str()) ? On : Moved;
}

Startup startup_action(const wstring& shortcut, const wstring& exe, const wstring& action) {
    const Startup state = startup_status(shortcut, exe);
    if (action == L"status" || state == Failed || state == Conflict) return state;
    if (action == L"disable") {
        if (state != Off && !DeleteFileW(shortcut.c_str())) return Failed;
        return startup_status(shortcut, exe);
    }
    // Moving the game must not silently rewrite a previously chosen location.
    if (!((action == L"enable" && state == Off) || (action == L"update" && state == Moved)))
        return state;
    const DWORD attr = GetFileAttributesW(exe.c_str());
    if (attr == INVALID_FILE_ATTRIBUTES || (attr & FILE_ATTRIBUTE_DIRECTORY)) return Failed;
    Com<IShellLinkW> link;
    Com<IPersistFile> file;
    // IShellLink stores a separate absolute path and working directory.
    // No arguments, shell interpretation, quoting rules or hidden window.
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&link.p))) ||
        FAILED(link->SetPath(exe.c_str())) ||
        FAILED(link->SetWorkingDirectory(exe.substr(0, exe.find_last_of(L'\\') + 1).c_str())) ||
        FAILED(link->SetDescription(startup_label)) ||
        FAILED(link->SetShowCmd(SW_SHOWNORMAL)) ||
        FAILED(link->QueryInterface(IID_PPV_ARGS(&file.p))) ||
        FAILED(file->Save(shortcut.c_str(), TRUE))) return Failed;
    return startup_status(shortcut, exe);
}

Startup startup(const wstring& action) {
    wchar_t dir[MAX_PATH]{}, path[MAX_PATH]{};
    const DWORD length = GetModuleFileNameW(nullptr, path, MAX_PATH);
    if (!length || length >= MAX_PATH) return Failed;
    const wstring helper(path);
    const auto slash = helper.find_last_of(L'\\');
    if (slash == wstring::npos) return Failed;
    const wstring exe = helper.substr(0, slash + 1) + L"Milkyfrog.exe";
    int flags = (action == L"enable") ? CSIDL_FLAG_CREATE : CSIDL_FLAG_DONT_VERIFY;
    if (SHGetFolderPathW(nullptr, CSIDL_STARTUP | flags, nullptr, SHGFP_TYPE_CURRENT, dir) != S_OK ||
        !dir[0]) return Failed;
    const wstring shortcut = wstring(dir) + L"\\Milkyfrog.lnk";
    if (exe.size() >= MAX_PATH || shortcut.size() >= MAX_PATH) return Failed;
    return startup_action(shortcut, exe, action);
}

bool decode(BYTE* bytes, DWORD count, Memory& alpha, Memory& legacy) {
    Com<IWICImagingFactory> factory;
    Com<IWICStream> stream;
    Com<IWICBitmapDecoder> decoder;
    Com<IWICBitmapFrameDecode> frame;
    Com<IWICFormatConverter> converter;
    if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IWICImagingFactory, reinterpret_cast<void**>(&factory.p))) ||
        FAILED(factory->CreateStream(&stream.p)) ||
        FAILED(stream->InitializeFromMemory(bytes, count)) ||
        FAILED(factory->CreateDecoderFromStream(stream.p, nullptr, WICDecodeMetadataCacheOnLoad, &decoder.p)) ||
        FAILED(decoder->GetFrame(0, &frame.p))) return false;
    UINT w = 0, h = 0;
    if (FAILED(frame->GetSize(&w, &h)) || !w || !h || uint64_t(w) * h > 16777216ULL) return false;
    if (FAILED(factory->CreateFormatConverter(&converter.p)) ||
        FAILED(converter->Initialize(frame.p, GUID_WICPixelFormat32bppBGRA,
            WICBitmapDitherTypeNone, nullptr, 0, WICBitmapPaletteTypeCustom))) return false;
    const UINT stride = w * 4, size = stride * h;
    std::vector<BYTE> pixels(size);
    if (FAILED(converter->CopyPixels(nullptr, stride, size, pixels.data()))) return false;

    BYTE* a = alpha.allocate(sizeof(BITMAPV5HEADER) + size);
    BYTE* b = legacy.allocate(sizeof(BITMAPINFOHEADER) + size);
    if (!a || !b) {
        alpha.unlock(); legacy.unlock();
        return false;
    }
    auto* hdr = reinterpret_cast<BITMAPV5HEADER*>(a);
    hdr->bV5Size = sizeof(*hdr);
    hdr->bV5Width = w; hdr->bV5Height = h;
    hdr->bV5Planes = 1; hdr->bV5BitCount = 32;
    hdr->bV5SizeImage = size; hdr->bV5Compression = BI_BITFIELDS;
    hdr->bV5RedMask = 0x00ff0000; hdr->bV5GreenMask = 0x0000ff00;
    hdr->bV5BlueMask = 0x000000ff; hdr->bV5AlphaMask = 0xff000000;
    hdr->bV5CSType = LCS_sRGB;
    hdr->bV5Intent = LCS_GM_IMAGES;
    auto* dib = reinterpret_cast<BITMAPINFOHEADER*>(b);
    dib->biSize = sizeof(*dib);
    dib->biWidth = w; dib->biHeight = h;
    dib->biPlanes = 1; dib->biBitCount = 32;
    dib->biSizeImage = size; dib->biCompression = BI_RGB;
    a += sizeof(*hdr); b += sizeof(*dib);
    for (UINT y = 0; y < h; ++y) {
        const BYTE* src = pixels.data() + (h - 1 - y) * stride;
        std::memcpy(a + y * stride, src, stride);
        for (UINT x = 0; x < stride; x += 4) {
            const unsigned opacity = src[x + 3];
            for (UINT c = 0; c < 3; ++c)
                b[y * stride + x + c] = BYTE((src[x + c] * opacity + 127) / 255 + 255 - opacity);
            b[y * stride + x + 3] = 255;
        }
    }
    alpha.unlock(); legacy.unlock();
    return true;
}

int copy_png(const wchar_t* path) {
    Memory png, alpha, legacy;
    HANDLE f = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    if (f == INVALID_HANDLE_VALUE) return 2;
    LARGE_INTEGER size{};
    if (!GetFileSizeEx(f, &size) || size.QuadPart < 8 || size.QuadPart > 67108864) {
        CloseHandle(f);
        return 3;
    }
    DWORD got = 0;
    BYTE* buf = png.allocate(size.LowPart);
    bool ok = buf && ReadFile(f, buf, size.LowPart, &got, nullptr) && got == size.LowPart;
    CloseHandle(f);
    if (ok) ok = !std::memcmp(buf, "\x89PNG\r\n\x1a\n", 8) && decode(buf, got, alpha, legacy);
    png.unlock();
    if (!ok) return 4;
    HWND owner = CreateWindowW(L"STATIC", L"", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, nullptr, nullptr);
    if (!owner) return 5;
    int result = 6;
    for (int attempt = 0; attempt < 12; ++attempt) {
        if (OpenClipboard(owner)) {
            if (EmptyClipboard()) {
                bool sent = png.publish(RegisterClipboardFormatW(L"PNG"));
                bool sent5 = alpha.publish(CF_DIBV5);
                bool sent1 = legacy.publish(CF_DIB);
                result = sent && (sent5 || sent1) ? 0 : 7;
            }
            CloseClipboard();
            break;
        }
        Sleep(25);
    }
    DestroyWindow(owner);
    return result;
}

constexpr UINT kTray = WM_APP + 3;
constexpr int kOpen = 101, kToggle = 102, kQuit = 103;
HWND game = nullptr;
DWORD game_pid = 0;
UINT explorer_started = 0;
NOTIFYICONDATAW tray{};
bool tray_added = false, auto_hidden = false, was_fullscreen = false, hotkey = false;
bool on_desktop = false;
HWND desktop_host = nullptr;
wstring folder;
std::string identity;

bool alive() {
    DWORD pid = 0;
    return IsWindow(game) && GetWindowThreadProcessId(game, &pid) && pid == game_pid;
}

// Godot 4.6 answers WM_NCHITTEST with HTTRANSPARENT over empty pixels.
// That reply alone doesn't route input to Explorer or another process.
// Mirror the game's answer in Windows' layered-window hit test without a
// clipping region, synthesizing clicks or changing any other window.
class PointerRouting {
    static constexpr LONG_PTR bits = WS_EX_LAYERED | WS_EX_TRANSPARENT;
    LONG_PTR original = 0;
    bool active = false;

    void apply(bool pass) {
        const LONG_PTR style = GetWindowLongPtrW(game, GWL_EXSTYLE);
        const LONG_PTR next = (style & ~bits) | (pass ? bits : original);
        if (style == next) return;
        SetLastError(0);
        if (!SetWindowLongPtrW(game, GWL_EXSTYLE, next) && GetLastError()) return;
        if (pass && !(style & WS_EX_LAYERED)) {
            // Keep the transparent Godot back buffer at full opacity.
            SetLayeredWindowAttributes(game, 0, 255, LWA_ALPHA);
        }
    }
public:
    bool start() {
        wchar_t title[128] = {};
        if (!alive() || !GetWindowTextW(game, title, 128) || wcsncmp(title, L"Milkyfrog", 9) != 0) return false;
        original = GetWindowLongPtrW(game, GWL_EXSTYLE) & bits;
        active = true;
        return true;
    }
    void tick() {
        if (!active || !alive() || !IsWindowVisible(game) || IsIconic(game)) return;
        RECT area{};
        if (!GetWindowRect(game, &area) || IsRectEmpty(&area)) return;
        // The game already tested the real pointer against sprite alpha,
        // furniture and UI. Query inside the client, even during a drag.
        const LPARAM point = MAKELPARAM((area.left + area.right) / 2, (area.top + area.bottom) / 2);
        DWORD_PTR reply = 0;
        if (!SendMessageTimeoutW(game, WM_NCHITTEST, 0, point, SMTO_ABORTIFHUNG | SMTO_BLOCK,
                                 45, &reply) || !alive()) return;
        const LRESULT hit = static_cast<LRESULT>(reply);
        if (hit == HTCLIENT || hit == HTTRANSPARENT) apply(hit == HTTRANSPARENT);
    }
    void stop() {
        if (active && alive()) apply(false);
        active = false;
    }
} pointer_routing;

bool write_message(const wchar_t* name, const std::string& value) {
    const wstring dest = folder + name;
    const wstring stage = dest + L".tmp";
    HANDLE f = CreateFileW(stage.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS,
                           FILE_ATTRIBUTE_NORMAL, nullptr);
    if (f == INVALID_HANDLE_VALUE) return false;
    DWORD n = 0;
    bool ok = WriteFile(f, value.data(), DWORD(value.size()), &n, nullptr) && n == value.size();
    CloseHandle(f);
    if (ok && MoveFileExW(stage.c_str(), dest.c_str(), MOVEFILE_REPLACE_EXISTING)) return true;
    DeleteFileW(stage.c_str());
    return false;
}

// Only ask the desktop folder view for positions. Keep the shell's child IDs
// opaque: no file names, link targets, contents, or Explorer memory access.
std::string desktop_icons() {
    Com<IShellWindows> windows;
    if (FAILED(CoCreateInstance(CLSID_ShellWindows, nullptr, CLSCTX_LOCAL_SERVER,
                                IID_PPV_ARGS(&windows.p)))) return {};
    VARIANT location{}, unused{};
    location.vt = VT_I4;
    location.lVal = CSIDL_DESKTOP;
    long handle = 0;
    Com<IDispatch> desktop;
    Com<IServiceProvider> services;
    Com<IShellBrowser> browser;
    Com<IShellView> view;
    Com<IFolderView2> items;
    HWND host = nullptr;
    if (windows->FindWindowSW(&location, &unused, SWC_DESKTOP, &handle,
                              SWFO_NEEDDISPATCH, &desktop.p) != S_OK || !desktop.p ||
        FAILED(desktop->QueryInterface(IID_PPV_ARGS(&services.p))) ||
        FAILED(services->QueryService(SID_STopLevelBrowser, IID_PPV_ARGS(&browser.p))) ||
        FAILED(browser->QueryActiveShellView(&view.p)) || !view.p ||
        FAILED(view->GetWindow(&host)) || !host ||
        FAILED(view->QueryInterface(IID_PPV_ARGS(&items.p)))) return {};
    HWND list = FindWindowExW(host, nullptr, L"SysListView32", nullptr);
    POINT origin{};
    int count = 0, size = 0;
    FOLDERVIEWMODE mode{};
    DWORD flags = 0;
    if (!list || !IsWindowVisible(list) || !ClientToScreen(list, &origin) ||
        (SUCCEEDED(items->GetCurrentFolderFlags(&flags)) && (flags & FWF_NOICONS)) ||
        FAILED(items->ItemCount(SVGIO_ALLVIEW, &count)) || count <= 0 ||
        FAILED(items->GetViewModeAndIconSize(&mode, &size)) || size <= 0) return {};

    // Item positions are client pixels, while shell icon sizes are in DIPs.
    // The entire desktop, including negative monitor offsets, shares one view.
    using DpiFn = UINT(WINAPI*)(HWND);
    const auto get_dpi = reinterpret_cast<DpiFn>(reinterpret_cast<void*>(
            GetProcAddress(GetModuleHandleW(L"user32.dll"), "GetDpiForWindow")));
    UINT dpi = get_dpi ? get_dpi(list) : 0;
    if (!dpi) {
        HDC dc = GetDC(list);
        if (!dc) return {};
        dpi = GetDeviceCaps(dc, LOGPIXELSX);
        ReleaseDC(list, dc);
    }
    const int side = MulDiv(size, dpi, 96);
    if (side <= 0) return {};
    std::string geometry;
    for (int i = 0; i < count && i < 2048; ++i) {
        PITEMID_CHILD item = nullptr;
        if (items->Item(i, &item) != S_OK || !item) continue;
        POINT pos{};
        const HRESULT result = items->GetItemPosition(item, &pos);
        CoTaskMemFree(item);
        if (result != S_OK) continue;
        char line[64];
        std::snprintf(line, sizeof(line), "%ld %ld %d %d\n",
                      origin.x + pos.x, origin.y + pos.y, side, side);
        geometry += line;
    }
    return geometry;
}

// A shell call can block while Explorer restarts. The worker only owns its
// output buffer and never touches a profile or the tray window, even on exit.
using IconResult = std::shared_ptr<std::string>;
unsigned __stdcall read_icons(void* arg) {
    std::unique_ptr<IconResult> result(static_cast<IconResult*>(arg));
    using DpiContext = HANDLE(WINAPI*)(HANDLE);
    const auto set_context = reinterpret_cast<DpiContext>(reinterpret_cast<void*>(
            GetProcAddress(GetModuleHandleW(L"user32.dll"), "SetThreadDpiAwarenessContext")));
    if (set_context) set_context(reinterpret_cast<HANDLE>(-4)); // PER_MONITOR_AWARE_V2
    if (SUCCEEDED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
        **result = desktop_icons();
        CoUninitialize();
    }
    return 0;
}

struct IconMonitor {
    HANDLE worker = nullptr;
    IconResult pending;
    ULONGLONG due = 0;
    bool enabled = false;
    std::string last;

    void publish(const std::string& data) {
        if (last == data && GetFileAttributesW((folder + L"icons.txt").c_str()) != INVALID_FILE_ATTRIBUTES) return;
        if (write_message(L"icons.txt", data)) last = data;
    }

    void poll() {
        const bool active = GetFileAttributesW((folder + L"roam.flag").c_str()) != INVALID_FILE_ATTRIBUTES;
        if (enabled != active) {
            enabled = active;
            due = 0; // discard a pending result from the previous roaming session
            last.clear();
            DeleteFileW((folder + L"icons.txt").c_str());
        }
        const ULONGLONG now = GetTickCount64();
        if (worker) {
            if (WaitForSingleObject(worker, 0) != WAIT_OBJECT_0) {
                if (enabled && now > due + 3000) publish({});
                return;
            }
            CloseHandle(worker);
            worker = nullptr;
            if (enabled && due) publish(*pending);
            pending.reset();
        }
        if (!enabled || now < due) return;
        due = now + 2000;
        pending = std::make_shared<std::string>();
        auto arg = new IconResult(pending);
        worker = reinterpret_cast<HANDLE>(_beginthreadex(nullptr, 0, read_icons, arg, 0, nullptr));
        if (!worker) {
            delete arg;
            pending.reset();
            publish({});
        }
    }

    void stop() {
        if (worker) CloseHandle(worker);
        worker = nullptr;
        pending.reset();
        if (enabled) DeleteFileW((folder + L"icons.txt").c_str());
    }
} icons;

bool fullscreen() {
    HWND fg = GetForegroundWindow();
    if (!fg || fg == GetDesktopWindow() || fg == GetShellWindow() || !IsWindowVisible(fg) || IsIconic(fg))
        return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(fg, &pid);
    if (!pid || pid == game_pid || pid == GetCurrentProcessId()) return false;
    wchar_t cls[128]{};
    GetClassNameW(fg, cls, 128);
    for (auto name : {L"Progman", L"WorkerW", L"Shell_TrayWnd", L"Shell_SecondaryTrayWnd"})
        if (!lstrcmpiW(cls, name)) return false;
    MONITORINFO info{};
    info.cbSize = sizeof(info);
    RECT rect{};
    if (!GetMonitorInfoW(MonitorFromWindow(fg, MONITOR_DEFAULTTONEAREST), &info) ||
        !GetClientRect(fg, &rect)) return false;
    MapWindowPoints(fg, HWND_DESKTOP, reinterpret_cast<POINT*>(&rect), 2);
    const RECT& screen = info.rcMonitor;
    return rect.left <= screen.left + 1 && rect.top <= screen.top + 1 &&
           rect.right >= screen.right - 1 && rect.bottom >= screen.bottom - 1;
}

void add_icon() {
    // Load our shared resource at shell size, even before the game paints a frame.
    // LR_SHARED gives Windows ownership of the handle across Explorer restarts.
    tray.hIcon = static_cast<HICON>(LoadImageW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(1),
        IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), LR_SHARED));
    if (!tray.hIcon) {
        DWORD_PTR value = 0;
        SendMessageTimeoutW(game, WM_GETICON, ICON_SMALL2, 0, SMTO_ABORTIFHUNG, 150, &value);
        tray.hIcon = reinterpret_cast<HICON>(value);
    }
    if (!tray.hIcon) tray.hIcon = reinterpret_cast<HICON>(GetClassLongPtrW(game, GCLP_HICONSM));
    if (!tray.hIcon) tray.hIcon = reinterpret_cast<HICON>(GetClassLongPtrW(game, GCLP_HICON));
    if (!tray.hIcon) tray.hIcon = LoadIconW(nullptr, IDI_APPLICATION);
    tray_added = Shell_NotifyIconW(NIM_ADD, &tray) != FALSE;
    if (tray_added) write_message(L"desk.ready", identity);
}

void action(int command) {
    if (!alive()) return;
    if (command == kQuit) {
        write_message(L"desk.cmd", "quit");
        return;
    }
    DeleteFileW((folder + L"hide.req").c_str());
    const bool show = command == kOpen || !IsWindowVisible(game);
    auto_hidden = false;
    ShowWindow(game, show ? SW_SHOWNOACTIVATE : SW_HIDE);
    if (command == kOpen) write_message(L"desk.cmd", "open");
}

// Keep an ordinary independent window immediately above the desktop icon
// host. Reparenting into Explorer would change DPI and input coordinates.
// Explorer can recreate its desktop on a monitor or wallpaper change.
HWND icon_host() {
    HWND progman = GetShellWindow();
    if (progman && FindWindowExW(progman, nullptr, L"SHELLDLL_DefView", nullptr)) return progman;
    HWND worker = nullptr;
    while ((worker = FindWindowExW(nullptr, worker, L"WorkerW", nullptr))) {
        if (FindWindowExW(worker, nullptr, L"SHELLDLL_DefView", nullptr)) return worker;
    }
    return progman;
}

void update_layer() {
    const bool behind = GetFileAttributesW((folder + L"desktop.flag").c_str()) != INVALID_FILE_ATTRIBUTES;
    constexpr UINT flags = SWP_NOACTIVATE | SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER | SWP_ASYNCWINDOWPOS;
    if (!behind) {
        if (on_desktop) SetWindowPos(game, HWND_TOPMOST, 0, 0, 0, 0, flags);
        on_desktop = false;
        return;
    }
    on_desktop = true;
    // A deliberate tray hide is not a Show Desktop minimization.
    if (!IsWindowVisible(game) || auto_hidden) return;
    if (IsIconic(game)) ShowWindowAsync(game, SW_SHOWNOACTIVATE);
    if (!IsWindow(desktop_host) || !FindWindowExW(desktop_host, nullptr, L"SHELLDLL_DefView", nullptr))
        desktop_host = icon_host();
    if (GetWindowLongPtrW(game, GWL_EXSTYLE) & WS_EX_TOPMOST)
        SetWindowPos(game, HWND_NOTOPMOST, 0, 0, 0, 0, flags);
    HWND after = HWND_BOTTOM;
    if (desktop_host) {
        after = GetWindow(desktop_host, GW_HWNDPREV);
        if (after == game) return;
        // Never join the always-on-top band when Explorer raises the desktop.
        if (!after || (GetWindowLongPtrW(after, GWL_EXSTYLE) & WS_EX_TOPMOST)) after = HWND_TOP;
    }
    SetWindowPos(game, after, 0, 0, 0, 0, flags);
}

void check(HWND window) {
    if (!alive()) {
        DestroyWindow(window);
        return;
    }
    if (!tray_added) add_icon();
    const wstring show = folder + L"show.req";
    if (GetFileAttributesW(show.c_str()) != INVALID_FILE_ATTRIBUTES && DeleteFileW(show.c_str()))
        action(kOpen);
    const wstring hide = folder + L"hide.req";
    if ((tray_added || hotkey) && GetFileAttributesW(hide.c_str()) != INVALID_FILE_ATTRIBUTES &&
        DeleteFileW(hide.c_str())) {
        auto_hidden = false;
        ShowWindow(game, SW_HIDE);
    }
    const bool full = GetFileAttributesW((folder + L"noauto.flag").c_str()) == INVALID_FILE_ATTRIBUTES &&
                      fullscreen();
    // Hide on the edge only. A manual restore during fullscreen takes priority.
    if (full && !was_fullscreen && IsWindowVisible(game)) {
        ShowWindow(game, SW_HIDE);
        auto_hidden = true;
    } else if (!full && auto_hidden) {
        ShowWindow(game, SW_SHOWNOACTIVATE);
        auto_hidden = false;
    }
    was_fullscreen = full;
    update_layer();
    icons.poll();
}

// Verify the saved PID against the registered game HWND. On Windows the engine's
// child-process table cannot identify another independently launched instance.
int existing_game(const wchar_t* directory) {
    const wstring base = wstring(directory) + L"/";
    auto read_id = [&](const wchar_t* name) -> unsigned long long {
        FILE* file = _wfopen((base + name).c_str(), L"rb");
        if (!file) return 0;
        char digits[32]{};
        std::fread(digits, 1, sizeof(digits) - 1, file);
        std::fclose(file);
        return std::strtoull(digits, nullptr, 10);
    };
    const DWORD pid = DWORD(read_id(L"session.pid"));
    if (!pid) return 1;
    for (int attempt = 0; attempt < 18; ++attempt) {
        const auto h = reinterpret_cast<HWND>(static_cast<uintptr_t>(read_id(L"desk.ready")));
        DWORD owner = 0;
        if (h && GetWindowThreadProcessId(h, &owner) && owner == pid) return 0;
        HANDLE process = OpenProcess(SYNCHRONIZE, FALSE, pid);
        if (!process) break;
        DWORD status = WaitForSingleObject(process, 100);
        CloseHandle(process);
        if (status != WAIT_TIMEOUT) break;
    }
    return 1;
}

void menu(HWND window) {
    POINT cursor{};
    GetCursorPos(&cursor);
    HMENU items = CreatePopupMenu();
    AppendMenuW(items, MF_STRING, kOpen, L"显示控制台");
    AppendMenuW(items, MF_STRING, kToggle, IsWindowVisible(game) ? L"隐藏桌宠" : L"显示桌宠");
    if (hotkey) AppendMenuW(items, MF_STRING | MF_GRAYED, 0, L"快捷键   Ctrl + Alt + F9");
    AppendMenuW(items, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(items, MF_STRING, kQuit, L"退出 Milkyfrog");
    SetMenuDefaultItem(items, kOpen, FALSE);
    SetForegroundWindow(window);
    const int selected = TrackPopupMenu(items, TPM_RETURNCMD | TPM_RIGHTBUTTON,
                                        cursor.x, cursor.y, 0, window, nullptr);
    DestroyMenu(items);
    PostMessageW(window, WM_NULL, 0, 0);
    if (selected) action(selected);
}

LRESULT CALLBACK procedure(HWND window, UINT msg, WPARAM w, LPARAM l) {
    if (explorer_started && msg == explorer_started) {
        desktop_host = nullptr;
        add_icon();
        return 0;
    }
    switch (msg) {
    case WM_TIMER:
        if (w == 2) pointer_routing.tick();
        else check(window);
        return 0;
    case WM_HOTKEY:
        if (w == 1) action(kToggle);
        return 0;
    case kTray:
        if (l == WM_LBUTTONDBLCLK) action(kOpen);
        else if (l == WM_RBUTTONUP) menu(window);
        return 0;
    case WM_DESTROY:
        KillTimer(window, 1);
        KillTimer(window, 2);
        pointer_routing.stop();
        icons.stop();
        if (hotkey) UnregisterHotKey(window, 1);
        if (tray_added) Shell_NotifyIconW(NIM_DELETE, &tray);
        if (alive() && !IsWindowVisible(game)) ShowWindow(game, SW_SHOWNOACTIVATE);
        {
            const wstring ready = folder + L"desk.ready";
            HANDLE f = CreateFileW(ready.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
                                   OPEN_EXISTING, 0, nullptr);
            if (f != INVALID_HANDLE_VALUE) {
                char content[64]{};
                DWORD n = 0;
                bool match = ReadFile(f, content, sizeof(content) - 1, &n, nullptr) && identity == content;
                CloseHandle(f);
                if (match) DeleteFileW(ready.c_str());
            }
        }
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(window, msg, w, l);
}

int run(HINSTANCE instance, const wchar_t* id, const wchar_t* directory) {
    wchar_t* end = nullptr;
    const unsigned long long raw = wcstoull(id, &end, 10);
    if (!raw || *end != 0 || !*directory) return 10;
    game = reinterpret_cast<HWND>(static_cast<uintptr_t>(raw));
    if (!IsWindow(game) || !GetWindowThreadProcessId(game, &game_pid)) return 11;
    char decimal[32]{};
    std::snprintf(decimal, sizeof(decimal), "%llu", raw);
    identity = decimal;
    folder = directory;
    if (folder.back() != L'\\' && folder.back() != L'/') folder += L'\\';
    WNDCLASSW cls{};
    cls.hInstance = instance;
    cls.lpfnWndProc = procedure;
    cls.lpszClassName = L"MilkyfrogTray";
    if (!RegisterClassW(&cls)) return 12;
    HWND window = CreateWindowW(cls.lpszClassName, L"Milkyfrog", WS_POPUP,
                                0, 0, 0, 0, nullptr, nullptr, instance, nullptr);
    if (!window) return 13;
    explorer_started = RegisterWindowMessageW(L"TaskbarCreated");
    hotkey = RegisterHotKey(window, 1, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, VK_F9) != FALSE;
    tray.cbSize = sizeof(tray);
    tray.hWnd = window;
    tray.uID = 1;
    tray.uFlags = NIF_TIP | NIF_ICON | NIF_MESSAGE;
    tray.uCallbackMessage = kTray;
    lstrcpynW(tray.szTip, L"Milkyfrog · 请勿复印奶蛙", 128);
    add_icon();
    if (!SetTimer(window, 1, 300, nullptr)) {
        DestroyWindow(window);
        return 14;
    }
    if (pointer_routing.start()) SetTimer(window, 2, 16, nullptr);
    MSG msg{};
    while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    return 0;
}
} // namespace

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int) {
    int count = 0;
    LPWSTR* args = CommandLineToArgvW(GetCommandLineW(), &count);
    int code = 1;
    if (args && count == 3) {
        if (!lstrcmpW(args[1], L"startup")) {
            code = Failed;
            if (SUCCEEDED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
                code = startup(args[2]);
                CoUninitialize();
            }
        } else if (!lstrcmpW(args[1], L"existing")) {
            code = existing_game(args[2]);
        } else if (!lstrcmpW(args[1], L"copy")) {
            if (SUCCEEDED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
                code = copy_png(args[2]);
                CoUninitialize();
            }
        } else {
            SetProcessDPIAware();
            code = run(instance, args[1], args[2]);
        }
    }
    if (args) LocalFree(args);
    return code;
}
