#include "flutter_window.h"

#include <dwmapi.h>
#include <optional>

#include "flutter/generated_plugin_registrant.h"

// MK Vault: DWM window attribute ids for the title bar colours below.
// Defined here as well in case the Windows SDK headers predate them;
// setting an attribute the OS does not support is a harmless no-op.
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif
#ifndef DWMWA_BORDER_COLOR
#define DWMWA_BORDER_COLOR 34
#endif
#ifndef DWMWA_CAPTION_COLOR
#define DWMWA_CAPTION_COLOR 35
#endif
#ifndef DWMWA_TEXT_COLOR
#define DWMWA_TEXT_COLOR 36
#endif

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // MK Vault: paint the native Windows title bar in the app's theme
  // colours, so the strip showing "MK Vault" matches the UI (near black
  // warm panel, cream title text, dark border) instead of the default
  // Windows colours. The exact colour attributes need Windows 11; on
  // Windows 10 they are ignored and the immersive dark mode still
  // applies, which already gives a dark title bar.
  HWND hwnd = GetHandle();
  BOOL dark_mode = TRUE;
  DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, &dark_mode,
                        sizeof(dark_mode));
  const COLORREF caption_color = RGB(0x17, 0x13, 0x0C);  // panel #17130C
  DwmSetWindowAttribute(hwnd, DWMWA_CAPTION_COLOR, &caption_color,
                        sizeof(caption_color));
  const COLORREF text_color = RGB(0xF4, 0xEC, 0xDA);  // text #F4ECDA
  DwmSetWindowAttribute(hwnd, DWMWA_TEXT_COLOR, &text_color,
                        sizeof(text_color));
  const COLORREF border_color = RGB(0x2E, 0x27, 0x18);  // border #2E2718
  DwmSetWindowAttribute(hwnd, DWMWA_BORDER_COLOR, &border_color,
                        sizeof(border_color));
  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
