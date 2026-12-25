#ifndef RUNNER_SHELL_CHANNEL_H_
#define RUNNER_SHELL_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <shellapi.h>
#include <shobjidl.h>

#include <memory>
#include <optional>
#include <string>
#include <vector>

// Pont entre Dart et Windows : cadre de fenêtre dessiné par l'application, icône près de
// l'horloge, progression dans la barre des tâches, notifications et instance unique.
class ShellChannel {
 public:
  ShellChannel(flutter::BinaryMessenger* messenger, HWND window);
  ~ShellChannel();

  // Retire la barre de titre de Windows en gardant l'ombre et le redimensionnement.
  static std::optional<LRESULT> HandleFrame(HWND window, UINT message, WPARAM wparam, LPARAM lparam);
  static bool ForwardToRunningInstance(const std::vector<std::string>& arguments);
  static const wchar_t* WindowTitle();

  std::optional<LRESULT> HandleMessage(HWND window, UINT message, WPARAM wparam, LPARAM lparam);
  void ShowFirstFrame();

 private:
  struct TrayItem {
    int id;
    std::wstring label;
    bool enabled;
  };

  void HandleCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void Send(const char* event, flutter::EncodableValue value = flutter::EncodableValue());
  void AddTrayIcon();
  void ShowTrayMenu();
  void Notify(const std::wstring& title, const std::wstring& body);
  void BringToFront();

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  ITaskbarList3* taskbar_ = nullptr;
  UINT taskbar_created_;
  bool tray_ = false;
  bool start_maximized_ = false;
  bool maximized_ = false;
  bool watch_clipboard_ = false;
  std::wstring tray_tip_;
  std::vector<TrayItem> tray_items_;
};

#endif  // RUNNER_SHELL_CHANNEL_H_
