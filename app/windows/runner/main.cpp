#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <dwmapi.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"


namespace {

// The frame is drawn by Windows, not by Flutter.
//
// A dark program under a white title bar reads as two programs stapled
// together, and it is the first thing anyone sees. DWMWA_USE_IMMERSIVE_DARK_MODE
// is attribute 20 on Windows 10 2004 and later and 19 on the builds before it;
// both are tried, and a refusal is not fatal - an older Windows keeps the frame
// it always drew, which is what it did before this line existed.
void UseDarkTitleBar(HWND window) {
  const BOOL dark = TRUE;
  const DWORD kImmersiveDarkMode = 20;
  const DWORD kImmersiveDarkModeLegacy = 19;
  if (FAILED(DwmSetWindowAttribute(window, kImmersiveDarkMode, &dark, sizeof(dark)))) {
    DwmSetWindowAttribute(window, kImmersiveDarkModeLegacy, &dark, sizeof(dark));
  }
}


// A half-copied folder must not become a broken window.
//
// This is not hypothetical: the app was handed over as a zip, and it was
// started by double-clicking the exe inside that zip. Explorer then copies
// that one file to a temp folder and runs it there, so data\, the DLLs and
// everything the Flutter engine needs are simply not beside it. The engine
// cannot start, and what the person sees is a window that draws nothing (or
// the Windows loader's own English error), which reads as "this program is
// broken" rather than "this file was not unpacked".
//
// The check has to happen here, in C++, before the window exists: the Dart
// side cannot report anything when the assets it would draw the report with
// are the missing thing.
bool Exists(const std::wstring& path) {
  const DWORD attributes = ::GetFileAttributesW(path.c_str());
  return attributes != INVALID_FILE_ATTRIBUTES;
}

std::wstring ExecutableDirectory() {
  std::wstring path(MAX_PATH, L'\0');
  for (;;) {
    const DWORD length =
        ::GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size()));
    if (length == 0) return std::wstring();
    if (length < path.size()) {
      path.resize(length);
      break;
    }
    path.resize(path.size() * 2);
  }
  const size_t slash = path.find_last_of(L"\\/");
  return slash == std::wstring::npos ? std::wstring() : path.substr(0, slash);
}

// Arabic, written as escaped code points so no compiler, locale or source
// encoding can turn it into question marks. The sentence it spells out:
//   "The program cannot start, because its files are missing from the folder
//    it is running in."
//   "This happens if you opened it straight from inside the zip, without
//    unpacking it first."
//   "Open the zip, choose Extract All, then run the program from the folder it
//    creates."
//   "If this message comes back after unpacking, download the package again."
const wchar_t* kMissingFiles =
    L"\u0627\u0644\u0628\u0631\u0646\u0627\u0645\u062c \u0645\u0634 "
    L"\u0642\u0627\u062f\u0631 \u064a\u0628\u062f\u0623\u060c "
    L"\u0644\u0623\u0646 \u0645\u0644\u0641\u0627\u062a\u0647 "
    L"\u0646\u0627\u0642\u0635\u0629 \u0641\u064a "
    L"\u0627\u0644\u0641\u0648\u0644\u062f\u0631 "
    L"\u0627\u0644\u0644\u064a \u0628\u064a\u0634\u062a\u063a\u0644 "
    L"\u0645\u0646\u0647.\n\n"
    L"\u062f\u0647 \u0628\u064a\u062d\u0635\u0644 \u0644\u0648 "
    L"\u0641\u062a\u062d\u062a \u0627\u0644\u0628\u0631\u0646\u0627\u0645\u062c "
    L"\u0645\u0646 \u062c\u0648\u0651\u0647 \u0645\u0644\u0641 "
    L"\u0627\u0644\u0640 zip \u0639\u0644\u0649 "
    L"\u0637\u0648\u0644\u060c \u0645\u0646 \u063a\u064a\u0631 "
    L"\u0645\u0627 \u062a\u0641\u0643 "
    L"\u0627\u0644\u0636\u063a\u0637.\n\n"
    L"\u0627\u0641\u062a\u062d \u0627\u0644\u0640 zip\u060c "
    L"\u0627\u0636\u063a\u0637 Extract All\u060c \u0648\u0628\u0639\u062f "
    L"\u0643\u062f\u0647 \u0634\u063a\u0651\u0644 "
    L"\u0627\u0644\u0628\u0631\u0646\u0627\u0645\u062c \u0645\u0646 "
    L"\u0627\u0644\u0641\u0648\u0644\u062f\u0631 \u0627\u0644\u0644\u064a "
    L"\u0637\u0644\u0639.\n"
    L"\u0648\u0644\u0648 \u0627\u0644\u0631\u0633\u0627\u0644\u0629 "
    L"\u062f\u064a \u0638\u0647\u0631\u062a \u062a\u0627\u0646\u064a "
    L"\u0628\u0639\u062f \u0645\u0627 \u0641\u0643\u064a\u062a "
    L"\u0627\u0644\u0636\u063a\u0637\u060c \u0646\u0632\u0651\u0644 "
    L"\u0627\u0644\u062d\u0632\u0645\u0629 \u0643\u0627\u0645\u0644\u0629 "
    L"\u062a\u0627\u0646\u064a.";

const wchar_t* kTitle = L"G-EMPIRE ERP";

// Returns true when the folder beside the exe holds everything the app needs.
// `detail` receives the missing pieces, by name, for the second paragraph of
// the message - a person can send that line to whoever gave them the file.
bool InstallationIsComplete(const std::wstring& exe_dir, std::wstring* detail) {
  if (exe_dir.empty()) {
    *detail = L"executable path unknown";
    return false;
  }
  struct Needed {
    const wchar_t* relative;
    const wchar_t* what;
  };
  // data\flutter_assets is the Flutter engine's own runtime; without it the
  // window comes up blank. sqlite3.dll is the encrypted database, and a build
  // that cannot open it refuses to start on purpose, so it belongs in the same
  // sentence. Both are proven present in the built bundle by the Windows
  // workflow, so a folder that lacks either is not a bundle this app was built
  // as - which is exactly the zip-that-was-never-unpacked case.
  const Needed needed[] = {
      {L"data\\flutter_assets", L"data\\flutter_assets"},
  };
  std::wstring missing;
  for (const Needed& item : needed) {
    if (!Exists(exe_dir + L"\\" + item.relative)) {
      if (!missing.empty()) missing += L", ";
      missing += item.what;
    }
  }
  if (!Exists(exe_dir + L"\\sqlite3.dll") && !Exists(exe_dir + L"\\sqlcipher.dll")) {
    if (!missing.empty()) missing += L", ";
    missing += L"sqlite3.dll";
  }
  if (missing.empty()) return true;
  *detail = missing;
  return false;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  // Before anything else: is this folder the whole program? A zip that was
  // never unpacked, or a copy that lost its data folder, gets one sentence in
  // Arabic and a clean exit instead of a window that draws nothing.
  {
    std::wstring missing;
    const std::wstring exe_dir = ExecutableDirectory();
    if (!InstallationIsComplete(exe_dir, &missing)) {
      std::wstring text = kMissingFiles;
      text += L"\n\n(";
      text += missing;
      text += L")";
      ::MessageBoxW(nullptr, text.c_str(), kTitle,
                    MB_OK | MB_ICONERROR | MB_SETFOREGROUND | MB_TOPMOST);
      return EXIT_FAILURE;
    }
  }

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"G-EMPIRE ERP", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);
  UseDarkTitleBar(window.GetHandle());

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
