#include "media_controls.h"

#include <coroutine>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.h>
#include <winrt/Windows.Storage.Streams.h>
#include <SystemMediaTransportControlsInterop.h>

#include <algorithm>
#include <chrono>
#include <string>

namespace {
using namespace winrt::Windows::Media;
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using Controls = SystemMediaTransportControls;
using Button = SystemMediaTransportControlsButton;
using Millis = std::chrono::milliseconds;
using winrt::Windows::Storage::Streams::RandomAccessStreamReference;

enum Command : WPARAM { kPlay, kPause, kNext, kPrevious, kSeek };

winrt::hstring Text(const Map& data, const char* key) {
  return winrt::to_hstring(std::get<std::string>(data.at(Value(key))));
}

class WindowsControls final : public MediaControls {
 public:
  WindowsControls(HWND window, flutter::BinaryMessenger* messenger)
      : window_(window),
        channel_(messenger, "anrit.music/windows_media",
                 &flutter::StandardMethodCodec::GetInstance()) {
    channel_.SetMethodCallHandler([this](const auto& call, auto result) {
      try {
        if (call.method_name() == "clear") {
          if (controls_) {
            controls_.PlaybackStatus(MediaPlaybackStatus::Stopped);
            controls_.IsEnabled(false);
            controls_.DisplayUpdater().ClearAll();
          }
        } else if (call.method_name() == "sync" && call.arguments()) {
          if (!controls_) Connect();
          Sync(std::get<Map>(*call.arguments()));
        } else {
          result->NotImplemented();
          return;
        }
        result->Success();
      } catch (...) {
        result->Error("media_controls", "Windows media controls unavailable");
      }
    });
  }

  ~WindowsControls() override {
    channel_.SetMethodCallHandler(nullptr);
    try {
      if (controls_) {
        controls_.ButtonPressed(button_);
        controls_.PlaybackPositionChangeRequested(seek_);
        controls_.IsEnabled(false);
      }
    } catch (...) {
      // Windows can tear down the media session before the app window.
    }
  }

  void Dispatch(WPARAM action, LPARAM position) noexcept override {
    static constexpr const char* methods[] = {"play", "pause", "next", "previous", "seek"};
    if (action > kSeek) return;
    channel_.InvokeMethod(methods[action],
                          std::make_unique<Value>(static_cast<int64_t>(position)));
  }

 private:
  void Connect() {
    auto factory = winrt::get_activation_factory<Controls, ISystemMediaTransportControlsInterop>();
    Controls session{nullptr};
    winrt::check_hresult(factory->GetForWindow(
        window_, winrt::guid_of<Controls>(), winrt::put_abi(session)));
    session.IsPlayEnabled(true);
    session.IsPauseEnabled(true);
    session.IsNextEnabled(true);
    session.IsPreviousEnabled(true);

    // WinRT callbacks run off the Flutter platform thread. Only pass integers.
    button_ = session.ButtonPressed([hwnd = window_](auto const&, auto const& args) {
      switch (args.Button()) {
        case Button::Play: PostMessageW(hwnd, kCommand, kPlay, 0); break;
        case Button::Pause: PostMessageW(hwnd, kCommand, kPause, 0); break;
        case Button::Next: PostMessageW(hwnd, kCommand, kNext, 0); break;
        case Button::Previous: PostMessageW(hwnd, kCommand, kPrevious, 0); break;
        default: break;
      }
    });
    try {
      seek_ = session.PlaybackPositionChangeRequested(
          [hwnd = window_](auto const&, auto const& args) {
            const auto ms = std::chrono::duration_cast<Millis>(args.RequestedPlaybackPosition());
            PostMessageW(hwnd, kCommand, kSeek, static_cast<LPARAM>(ms.count()));
          });
    } catch (...) {
      session.ButtonPressed(button_);
      throw;
    }
    controls_ = session;
  }

  void Sync(const Map& data) {
    if (data.count(Value("title"))) {
      auto display = controls_.DisplayUpdater();
      display.ClearAll();
      display.Type(MediaPlaybackType::Music);
      auto music = display.MusicProperties();
      music.Title(Text(data, "title"));
      music.Artist(Text(data, "artist"));
      music.AlbumTitle(Text(data, "album"));
      auto art = Text(data, "art");
      if (!art.empty()) {
        try {
          display.Thumbnail(RandomAccessStreamReference::CreateFromUri(
              winrt::Windows::Foundation::Uri(art)));
        } catch (const winrt::hresult_error&) {
          // An invalid cover must not hide the song or disable controls.
        }
      }
      display.Update();
    }

    const auto duration = data.at(Value("duration")).LongValue();
    const auto position = data.at(Value("position")).LongValue();
    SystemMediaTransportControlsTimelineProperties timeline;
    timeline.StartTime(Millis(0));
    timeline.MinSeekTime(Millis(0));
    timeline.EndTime(Millis(duration));
    timeline.MaxSeekTime(Millis(duration));
    timeline.Position(Millis(std::clamp<int64_t>(position, 0, duration)));
    controls_.UpdateTimelineProperties(timeline);
    controls_.PlaybackRate(std::get<double>(data.at(Value("speed"))));
    controls_.PlaybackStatus(std::get<bool>(data.at(Value("playing")))
                                 ? MediaPlaybackStatus::Playing
                                 : MediaPlaybackStatus::Paused);
    controls_.IsEnabled(true);
  }

  HWND window_;
  flutter::MethodChannel<Value> channel_;
  Controls controls_{nullptr};
  winrt::event_token button_{};
  winrt::event_token seek_{};
};
}  // namespace

std::unique_ptr<MediaControls> MediaControls::Create(HWND window,
                                                   flutter::BinaryMessenger* messenger) {
  return std::make_unique<WindowsControls>(window, messenger);
}
