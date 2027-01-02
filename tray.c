#include <windows.h>

/* Windows sends these messages straight to a window procedure, which Blood cannot provide.
   This one posts them to the queue, where `stay` in main.blood reads them. */
static LRESULT CALLBACK tray_proc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
    static UINT taskbar_created;
    if (!taskbar_created) taskbar_created = RegisterWindowMessageW(L"TaskbarCreated");
    if (message == WM_APP) PostMessageW(hwnd, WM_APP + 1, wparam, lparam);
    if (message == taskbar_created) PostMessageW(hwnd, WM_APP + 2, 0, 0);
    return DefWindowProcW(hwnd, message, wparam, lparam);
}

void lancet_tray_proc(unsigned long long hwnd) {
    SetWindowLongPtrW((HWND)hwnd, GWLP_WNDPROC, (LONG_PTR)tray_proc);
}
