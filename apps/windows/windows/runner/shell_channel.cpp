#include "shell_channel.h"

#include <flutter/standard_method_codec.h>
#include <shlobj.h>
#include <windowsx.h>

#include <algorithm>

#include "resource.h"
#include "utils.h"

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

constexpr UINT kTrayMessage = WM_APP + 1;
constexpr UINT kQuitMessage = WM_APP + 2;
constexpr ULONG_PTR kArgumentsMessage = 0x464C5558;  // « FLUX »
bool g_fullscreen = false;
constexpr int kMinWidth = 380;
constexpr int kMinHeight = 600;

std::wstring Wide(const std::string& text) {
  if (text.empty()) return L"";
  const int size = ::MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  std::wstring out(size, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size);
  return out;
}

const EncodableValue* Find(const EncodableValue* value, const char* key) {
  const auto* map = value ? std::get_if<EncodableMap>(value) : nullptr;
  if (!map) return nullptr;
  const auto it = map->find(EncodableValue(key));
  return it == map->end() ? nullptr : &it->second;
}

std::wstring Text(const EncodableValue* args, const char* key) {
  const auto* v = Find(args, key);
  const auto* s = v ? std::get_if<std::string>(v) : nullptr;
  return s ? Wide(*s) : L"";
}

bool Flag(const EncodableValue* value) {
  const auto* b = value ? std::get_if<bool>(value) : nullptr;
  return b && *b;
}

int Number(const EncodableValue* value, int fallback) {
  if (value) {
    if (const auto* i = std::get_if<int32_t>(value)) return *i;
    if (const auto* l = std::get_if<int64_t>(value)) return static_cast<int>(*l);
    if (const auto* d = std::get_if<double>(value)) return static_cast<int>(*d);
  }
  return fallback;
}

// Les essais utilisent un dossier de données séparé : ils ne parlent pas à l'application installée.
const std::wstring& Identity() {
  static const std::wstring title = [] {
    std::wstring name = L"KAYZEN Flux";
    if (::GetEnvironmentVariableW(L"KAYZEN_DATA_DIR", nullptr, 0) > 0) name += L" (essai)";
    return name;
  }();
  return title;
}

int FrameThickness(HWND window) {
  const UINT dpi = ::GetDpiForWindow(window);
  return ::GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) + ::GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}

}  // namespace

const wchar_t* ShellChannel::WindowTitle() { return Identity().c_str(); }

bool ShellChannel::ForwardToRunningInstance(const std::vector<std::string>& arguments) {
  static HANDLE mutex = ::CreateMutexW(nullptr, FALSE, (L"Local\\" + Identity()).c_str());
  if (!mutex || ::GetLastError() != ERROR_ALREADY_EXISTS) return false;
  HWND other = nullptr;
  for (int i = 0; i < 40 && !other; i++) {
    other = ::FindWindowW(L"KAYZEN_FLUX_WINDOW", WindowTitle());
    if (!other) ::Sleep(100);
  }
  if (!other) return false;
  std::string joined;
  for (const auto& a : arguments) joined += a + "\n";
  COPYDATASTRUCT data{kArgumentsMessage, static_cast<DWORD>(joined.size()), joined.data()};
  DWORD pid = 0;
  ::GetWindowThreadProcessId(other, &pid);
  ::AllowSetForegroundWindow(pid);
  ::SendMessageTimeoutW(other, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 5000, nullptr);
  return true;
}

std::optional<LRESULT> ShellChannel::HandleFrame(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  switch (message) {
    case WM_NCCALCSIZE:
      if (wparam) {
        if (g_fullscreen) return 0;
        auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
        const LONG top = params->rgrc[0].top;
        const LRESULT result = ::DefWindowProcW(window, message, wparam, lparam);
        if (result != 0) return result;
        params->rgrc[0].top = top + (::IsZoomed(window) ? FrameThickness(window) : 0);
        return 0;
      }
      break;
    case WM_GETMINMAXINFO: {
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      const UINT dpi = ::GetDpiForWindow(window);
      info->ptMinTrackSize.x = ::MulDiv(kMinWidth, dpi, 96);
      info->ptMinTrackSize.y = ::MulDiv(kMinHeight, dpi, 96);
      return 0;
    }
  }
  return std::nullopt;
}

ShellChannel::ShellChannel(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window), taskbar_created_(::RegisterWindowMessageW(L"TaskbarCreated")) {
  channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "flux/shell", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) { HandleCall(call, std::move(result)); });
  if (SUCCEEDED(::CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&taskbar_)))) {
    taskbar_->HrInit();
  }
  ::SetWindowPos(window_, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED);
}

ShellChannel::~ShellChannel() {
  if (tray_) {
    NOTIFYICONDATAW icon{sizeof(icon)};
    icon.hWnd = window_;
    icon.uID = 1;
    ::Shell_NotifyIconW(NIM_DELETE, &icon);
  }
  if (watch_clipboard_) ::RemoveClipboardFormatListener(window_);
  if (taskbar_) taskbar_->Release();
}

void ShellChannel::ShowFirstFrame() {
  if (::IsWindowVisible(window_)) return;
  ::ShowWindow(window_, start_maximized_ ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL);
}

void ShellChannel::Send(const char* event, EncodableValue value) {
  channel_->InvokeMethod(event, std::make_unique<EncodableValue>(std::move(value)));
}

void ShellChannel::BringToFront() {
  ::ShowWindow(window_, ::IsIconic(window_) ? SW_RESTORE : SW_SHOW);
  ::SetForegroundWindow(window_);
}

void ShellChannel::AddTrayIcon() {
  NOTIFYICONDATAW icon{sizeof(icon)};
  icon.hWnd = window_;
  icon.uID = 1;
  icon.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP | NIF_SHOWTIP;
  icon.uCallbackMessage = kTrayMessage;
  icon.hIcon = static_cast<HICON>(::LoadImageW(::GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
                                               ::GetSystemMetrics(SM_CXSMICON), ::GetSystemMetrics(SM_CYSMICON), LR_SHARED));
  wcsncpy_s(icon.szTip, tray_tip_.c_str(), _TRUNCATE);
  if (::Shell_NotifyIconW(tray_ ? NIM_MODIFY : NIM_ADD, &icon)) {
    if (!tray_) {
      icon.uVersion = NOTIFYICON_VERSION_4;
      ::Shell_NotifyIconW(NIM_SETVERSION, &icon);
    }
    tray_ = true;
  }
}

void ShellChannel::ShowTrayMenu() {
  HMENU menu = ::CreatePopupMenu();
  for (const auto& item : tray_items_) {
    if (item.label.empty()) {
      ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    } else {
      ::AppendMenuW(menu, MF_STRING | (item.enabled ? 0 : MF_GRAYED), item.id, item.label.c_str());
    }
  }
  if (!tray_items_.empty()) ::SetMenuDefaultItem(menu, tray_items_.front().id, FALSE);
  POINT at;
  ::GetCursorPos(&at);
  ::SetForegroundWindow(window_);
  const int chosen = ::TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, at.x, at.y, 0, window_, nullptr);
  ::PostMessageW(window_, WM_NULL, 0, 0);
  ::DestroyMenu(menu);
  if (chosen > 0) Send("trayItem", EncodableValue(chosen));
}

void ShellChannel::Notify(const std::wstring& title, const std::wstring& body) {
  if (!tray_) return;
  NOTIFYICONDATAW icon{sizeof(icon)};
  icon.hWnd = window_;
  icon.uID = 1;
  icon.uFlags = NIF_INFO;
  icon.dwInfoFlags = NIIF_USER | NIIF_LARGE_ICON | NIIF_RESPECT_QUIET_TIME;
  icon.hBalloonIcon = static_cast<HICON>(::LoadImageW(::GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
                                                      ::GetSystemMetrics(SM_CXICON), ::GetSystemMetrics(SM_CYICON), LR_SHARED));
  wcsncpy_s(icon.szInfoTitle, title.c_str(), _TRUNCATE);
  wcsncpy_s(icon.szInfo, body.c_str(), _TRUNCATE);
  ::Shell_NotifyIconW(NIM_MODIFY, &icon);
}

std::optional<LRESULT> ShellChannel::HandleMessage(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  if (message == taskbar_created_ && tray_) {
    tray_ = false;
    AddTrayIcon();
    return 0;
  }
  switch (message) {
    case WM_CLOSE:
      Send("closeRequested");
      return 0;
    case kQuitMessage:
      ::DestroyWindow(window);
      return 0;
    case WM_SIZE: {
      const bool maximized = wparam == SIZE_MAXIMIZED;
      if (wparam != SIZE_MINIMIZED && maximized != maximized_) {
        maximized_ = maximized;
        Send("maximized", EncodableValue(maximized));
      }
      break;
    }
    case WM_ACTIVATE:
      Send("focused", EncodableValue(LOWORD(wparam) != WA_INACTIVE));
      break;
    case WM_EXITSIZEMOVE:
      Send("moved");
      break;
    case WM_CLIPBOARDUPDATE:
      Send("clipboard");
      return 0;
    case WM_COPYDATA: {
      const auto* data = reinterpret_cast<COPYDATASTRUCT*>(lparam);
      if (data && data->dwData == kArgumentsMessage && data->cbData < 64 * 1024) {
        BringToFront();
        Send("arguments", EncodableValue(std::string(static_cast<const char*>(data->lpData), data->cbData)));
        return TRUE;
      }
      break;
    }
    case kTrayMessage:
      switch (LOWORD(lparam)) {
        case NIN_SELECT:
        case NIN_KEYSELECT:
          Send("trayClick");
          break;
        case NIN_BALLOONUSERCLICK:
          BringToFront();
          Send("notificationClick");
          break;
        case WM_CONTEXTMENU:
          ShowTrayMenu();
          break;
      }
      return 0;
  }
  return std::nullopt;
}

void ShellChannel::HandleCall(const flutter::MethodCall<EncodableValue>& call,
                              std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const std::string& name = call.method_name();
  const EncodableValue* args = call.arguments();
  if (name == "info") {
    BOOL animations = TRUE;
    ::SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animations, 0);
    PWSTR folder = nullptr;
    std::string downloads;
    if (SUCCEEDED(::SHGetKnownFolderPath(FOLDERID_Downloads, 0, nullptr, &folder))) downloads = Utf8FromUtf16(folder);
    ::CoTaskMemFree(folder);
    result->Success(EncodableValue(EncodableMap{
        {EncodableValue("animations"), EncodableValue(animations != FALSE)},
        {EncodableValue("downloads"), EncodableValue(downloads)},
    }));
    return;
  }
  if (name == "minimize") {
    ::ShowWindow(window_, SW_MINIMIZE);
  } else if (name == "toggleMaximize") {
    ::PostMessageW(window_, WM_SYSCOMMAND, ::IsZoomed(window_) ? SC_RESTORE : SC_MAXIMIZE, 0);
  } else if (name == "drag") {
    ::ReleaseCapture();
    ::PostMessageW(window_, WM_SYSCOMMAND, SC_MOVE | HTCAPTION, 0);
  } else if (name == "resizeTop") {
    ::ReleaseCapture();
    ::PostMessageW(window_, WM_SYSCOMMAND, SC_SIZE | WMSZ_TOP, 0);
  } else if (name == "fullscreen") {
    static WINDOWPLACEMENT before{sizeof(before)};
    const bool on = Flag(args);
    if (on != g_fullscreen) {
      const LONG style = ::GetWindowLongW(window_, GWL_STYLE);
      if (on) {
        ::GetWindowPlacement(window_, &before);
        MONITORINFO monitor{sizeof(monitor)};
        ::GetMonitorInfoW(::MonitorFromWindow(window_, MONITOR_DEFAULTTONEAREST), &monitor);
        const RECT& r = monitor.rcMonitor;
        g_fullscreen = true;
        ::SetWindowLongW(window_, GWL_STYLE, style & ~WS_OVERLAPPEDWINDOW);
        ::SetWindowPos(window_, HWND_TOP, r.left, r.top, r.right - r.left, r.bottom - r.top, SWP_FRAMECHANGED | SWP_NOOWNERZORDER);
      } else {
        g_fullscreen = false;
        ::SetWindowLongW(window_, GWL_STYLE, style | WS_OVERLAPPEDWINDOW);
        ::SetWindowPlacement(window_, &before);
        ::SetWindowPos(window_, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED);
      }
    }
  } else if (name == "hide") {
    ::ShowWindow(window_, SW_HIDE);
  } else if (name == "show") {
    BringToFront();
  } else if (name == "quit") {
    // Différé : le moteur Flutter ne doit pas être détruit pendant qu'il nous appelle.
    ::PostMessageW(window_, kQuitMessage, 0, 0);
  } else if (name == "getPlacement") {
    WINDOWPLACEMENT p{sizeof(p)};
    ::GetWindowPlacement(window_, &p);
    const RECT& r = p.rcNormalPosition;
    const bool zoomed = p.showCmd == SW_SHOWMAXIMIZED || (p.showCmd == SW_SHOWMINIMIZED && (p.flags & WPF_RESTORETOMAXIMIZED));
    result->Success(EncodableValue(EncodableList{
        EncodableValue(static_cast<int>(r.left)), EncodableValue(static_cast<int>(r.top)), EncodableValue(static_cast<int>(r.right - r.left)),
        EncodableValue(static_cast<int>(r.bottom - r.top)), EncodableValue(zoomed ? 1 : 0)}));
    return;
  } else if (name == "setPlacement") {
    const auto* list = args ? std::get_if<EncodableList>(args) : nullptr;
    RECT r{};
    if (list && list->size() == 5) {
      r.left = Number(&(*list)[0], 0);
      r.top = Number(&(*list)[1], 0);
      r.right = r.left + Number(&(*list)[2], 1360);
      r.bottom = r.top + Number(&(*list)[3], 900);
      start_maximized_ = Number(&(*list)[4], 0) == 1;
    }
    const UINT visible = ::IsWindowVisible(window_) ? SW_SHOWNA : SW_HIDE;
    // Écran débranché ou premier lancement : fenêtre centrée, jamais plus grande que l'écran.
    if (r.right - r.left < 200 || !::MonitorFromRect(&r, MONITOR_DEFAULTTONULL)) {
      MONITORINFO monitor{sizeof(monitor)};
      ::GetMonitorInfoW(::MonitorFromPoint(POINT{0, 0}, MONITOR_DEFAULTTOPRIMARY), &monitor);
      const RECT& work = monitor.rcWork;
      const UINT dpi = ::GetDpiForWindow(window_);
      const int room_w = work.right - work.left - 40, room_h = work.bottom - work.top - 40;
      const int w = (std::min)(::MulDiv(1360, dpi, 96), room_w), h = (std::min)(::MulDiv(900, dpi, 96), room_h);
      r.left = work.left + (work.right - work.left - w) / 2;
      r.top = work.top + (work.bottom - work.top - h) / 2;
      r.right = r.left + w;
      r.bottom = r.top + h;
      ::SetWindowPos(window_, nullptr, r.left, r.top, r.right - r.left, r.bottom - r.top, SWP_NOZORDER | SWP_NOACTIVATE);
    } else {
      // Même repère que GetWindowPlacement. Deux passages : le premier peut changer d'écran, donc
      // d'échelle, et Windows redimensionne alors la fenêtre ; le second rétablit la taille voulue.
      WINDOWPLACEMENT p{sizeof(p)};
      p.rcNormalPosition = r;
      p.showCmd = visible;
      ::SetWindowPlacement(window_, &p);
      ::SetWindowPlacement(window_, &p);
    }
  } else if (name == "setTray") {
    tray_tip_ = Text(args, "tooltip");
    tray_items_.clear();
    const auto* items = Find(args, "items");
    if (const auto* list = items ? std::get_if<EncodableList>(items) : nullptr) {
      for (const auto& item : *list) {
        tray_items_.push_back({Number(Find(&item, "id"), 0), Text(&item, "label"), Flag(Find(&item, "enabled"))});
      }
    }
    AddTrayIcon();
  } else if (name == "notify") {
    Notify(Text(args, "title"), Text(args, "body"));
  } else if (name == "progress") {
    if (taskbar_) {
      const int value = Number(Find(args, "value"), -1);
      const auto state = Text(args, "state");
      if (state == L"none") {
        taskbar_->SetProgressState(window_, TBPF_NOPROGRESS);
      } else {
        taskbar_->SetProgressState(window_, state == L"error" ? TBPF_ERROR : state == L"paused" ? TBPF_PAUSED : value < 0 ? TBPF_INDETERMINATE : TBPF_NORMAL);
        if (value >= 0) taskbar_->SetProgressValue(window_, value, 1000);
      }
    }
  } else if (name == "watchClipboard") {
    const bool on = Flag(args);
    if (on != watch_clipboard_) on ? ::AddClipboardFormatListener(window_) : ::RemoveClipboardFormatListener(window_);
    watch_clipboard_ = on;
  } else if (name == "open") {
    const auto* target = args ? std::get_if<std::string>(args) : nullptr;
    const auto code = target ? reinterpret_cast<INT_PTR>(::ShellExecuteW(window_, L"open", Wide(*target).c_str(), nullptr, nullptr, SW_SHOWNORMAL)) : 0;
    result->Success(EncodableValue(code > 32));
    return;
  } else {
    result->NotImplemented();
    return;
  }
  result->Success();
}
