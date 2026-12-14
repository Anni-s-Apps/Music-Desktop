#pragma once

#include <flutter/binary_messenger.h>
#include <windows.h>
#include <memory>

class MediaControls {
 public:
  static constexpr UINT kCommand = WM_APP + 0x321;
  static std::unique_ptr<MediaControls> Create(HWND window,
                                              flutter::BinaryMessenger* messenger);
  virtual ~MediaControls() = default;
  virtual void Dispatch(WPARAM action, LPARAM position) noexcept = 0;
};
