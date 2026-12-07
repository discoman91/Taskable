#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <variant>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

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
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "taskable/system",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (call.method_name() != "setAppIcon" || !args) {
      result->NotImplemented();
      return;
    }
    const auto found = args->find(flutter::EncodableValue("accent"));
    if (found != args->end()) {
      if (const auto* accent = std::get_if<std::string>(&found->second)) {
        SetAppIcon(*accent);
      }
    }
    result->Success();
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetAppIcon(const std::string& accent) {
  // Couleurs de `AppAccent` (lib/config/accent.dart) ; inconnue : l'orange.
  static const struct {
    const char* name;
    int id;
  } kIcons[] = {
      {"green", IDI_APP_ICON_GREEN},
      {"blue", IDI_APP_ICON_BLUE},
      {"yellow", IDI_APP_ICON_YELLOW},
      {"red", IDI_APP_ICON_RED},
      {"purple", IDI_APP_ICON_PURPLE},
      {"pink", IDI_APP_ICON_PINK},
      {"teal", IDI_APP_ICON_TEAL},
      {"indigo", IDI_APP_ICON_INDIGO},
      {"brown", IDI_APP_ICON_BROWN},
  };
  int id = IDI_APP_ICON;
  for (const auto& icon : kIcons) {
    if (accent == icon.name) {
      id = icon.id;
    }
  }
  const auto apply = [this, id](WPARAM kind, int width, int height) {
    HANDLE icon = LoadImage(GetModuleHandle(nullptr), MAKEINTRESOURCE(id),
                            IMAGE_ICON, GetSystemMetrics(width),
                            GetSystemMetrics(height), LR_SHARED);
    if (icon) {
      SendMessage(GetHandle(), WM_SETICON, kind,
                  reinterpret_cast<LPARAM>(icon));
    }
  };
  apply(ICON_BIG, SM_CXICON, SM_CYICON);
  apply(ICON_SMALL, SM_CXSMICON, SM_CYSMICON);
}

void FlutterWindow::OnDestroy() {
  channel_ = nullptr;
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
