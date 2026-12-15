#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

// Locate the primary window by executable path, then deliver a file URI using
// the app_links WM_COPYDATA protocol. The mutex covers the startup interval.
static bool ForwardToPrimary(const std::vector<std::string>& arguments) {
  struct Search { HWND window = nullptr; wchar_t executable[MAX_PATH] = {}; };
  Search search;
  ::GetModuleFileNameW(nullptr, search.executable, MAX_PATH);
  ::EnumWindows([](HWND hwnd, LPARAM data) -> BOOL {
    auto* state = reinterpret_cast<Search*>(data);
    wchar_t name[64] = {};
    ::GetClassNameW(hwnd, name, 64);
    if (wcscmp(name, L"FLUTTER_RUNNER_WIN32_WINDOW") != 0) return TRUE;
    DWORD pid = 0;
    ::GetWindowThreadProcessId(hwnd, &pid);
    HANDLE process = ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!process) return TRUE;
    wchar_t executable[MAX_PATH] = {};
    DWORD length = MAX_PATH;
    const BOOL found = ::QueryFullProcessImageNameW(process, 0, executable, &length);
    ::CloseHandle(process);
    if (found && _wcsicmp(executable, state->executable) == 0) {
      state->window = hwnd;
      return FALSE;
    }
    return TRUE;
  }, reinterpret_cast<LPARAM>(&search));
  if (!search.window) return false;

  if (!arguments.empty()) {
    std::string uri;
    if (arguments[0].rfind("file:", 0) == 0) {
      uri = arguments[0];
    } else {
      int argc = 0;
      wchar_t** argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
      if (!argv || argc < 2) {
        if (argv) ::LocalFree(argv);
        return false;
      }
      DWORD size = ::GetFullPathNameW(argv[1], 0, nullptr, nullptr);
      std::wstring absolute(size, L'\0');
      if (!size || !::GetFullPathNameW(argv[1], size, absolute.data(), nullptr)) {
        ::LocalFree(argv);
        return false;
      }
      ::LocalFree(argv);
      std::string path = Utf8FromUtf16(absolute.c_str());
      uri = "file:///";
      const char hex[] = "0123456789ABCDEF";
      for (unsigned char ch : path) {
        if (ch == '\\') uri += '/';
        else if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
                 (ch >= '0' && ch <= '9') || ch == ':' || ch == '/' ||
                 ch == '-' || ch == '_' || ch == '.' || ch == '~') uri += ch;
        else { uri += '%'; uri += hex[ch >> 4]; uri += hex[ch & 15]; }
      }
      if (path.size() >= 2 && path[0] == '\\' && path[1] == '\\') {
        uri.erase(7, 3);
      }
    }
    COPYDATASTRUCT message = {};
    message.dwData = WM_USER + 2;
    message.cbData = static_cast<DWORD>(uri.size() + 1);
    message.lpData = const_cast<char*>(uri.c_str());
    DWORD_PTR result = FALSE;
    if (!::SendMessageTimeoutW(search.window, WM_COPYDATA, 0,
          reinterpret_cast<LPARAM>(&message), SMTO_ABORTIFHUNG, 1000, &result) ||
        result != TRUE) return false;
  }
  if (::IsIconic(search.window)) ::ShowWindow(search.window, SW_RESTORE);
  ::SetForegroundWindow(search.window);
  return true;
}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  const auto command_line_arguments = GetCommandLineArguments();

  // Keep the mutex open for the process lifetime, including engine startup.
  const HANDLE instance_mutex =
      ::CreateMutexW(nullptr, FALSE, L"Local\\com.huangshi10492.fldanplay");
  if (!instance_mutex) {
    return EXIT_FAILURE;
  }
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    ::CloseHandle(instance_mutex);
    // The primary window may still be registering its plugins.
    const ULONGLONG deadline = ::GetTickCount64() + 5000;
    do {
      if (ForwardToPrimary(command_line_arguments)) {
        return EXIT_SUCCESS;
      }
      ::Sleep(100);
    } while (::GetTickCount64() < deadline);
    return EXIT_FAILURE;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(command_line_arguments);

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"fldanplay", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
