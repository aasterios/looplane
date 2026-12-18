#include "audio_service_win_plugin.h"

// This must be included before many other Windows headers.
#include <windows.h>

#include <flutter/standard_method_codec.h>

#include <exception>
#include <functional>
#include <memory>
#include <iostream>
#include <optional>
#include <string>
#include <utility>
#include <variant>

#include "platform_dispatcher.h"
#include "smtc_session.h"

namespace audio_service_win {

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

// Only one engine (the main window) owns the system media controls; engines
// of secondary windows skip registration.
bool g_registered = false;

const EncodableValue* Find(const EncodableMap* args, const char* key) {
  if (args == nullptr) return nullptr;
  auto it = args->find(EncodableValue(key));
  if (it == args->end() || it->second.IsNull()) return nullptr;
  return &it->second;
}

std::wstring GetString(const EncodableMap* args, const char* key) {
  const EncodableValue* v = Find(args, key);
  if (v == nullptr) return {};
  if (const auto* s = std::get_if<std::string>(v)) {
    return std::wstring(winrt::to_hstring(*s));
  }
  return {};
}

int64_t GetInt(const EncodableMap* args, const char* key, int64_t fallback) {
  const EncodableValue* v = Find(args, key);
  if (v == nullptr) return fallback;
  if (const auto* i = std::get_if<int32_t>(v)) return *i;
  if (const auto* l = std::get_if<int64_t>(v)) return *l;
  if (const auto* d = std::get_if<double>(v)) return static_cast<int64_t>(*d);
  return fallback;
}

bool GetBool(const EncodableMap* args, const char* key, bool fallback) {
  const EncodableValue* v = Find(args, key);
  if (v == nullptr) return fallback;
  if (const auto* b = std::get_if<bool>(v)) return *b;
  return fallback;
}

double GetDouble(const EncodableMap* args, const char* key, double fallback) {
  const EncodableValue* v = Find(args, key);
  if (v == nullptr) return fallback;
  if (const auto* d = std::get_if<double>(v)) return *d;
  if (const auto* i = std::get_if<int32_t>(v)) return *i;
  if (const auto* l = std::get_if<int64_t>(v)) return static_cast<double>(*l);
  return fallback;
}

PlaybackStatus ToStatus(int64_t value) {
  switch (value) {
    case 0: return PlaybackStatus::kPlaying;
    case 2: return PlaybackStatus::kStopped;
    case 3: return PlaybackStatus::kChanging;
    case 1:
    default: return PlaybackStatus::kPaused;
  }
}

// Errors of queued SMTC work have no caller to return to any more.
void Log(const std::optional<std::string>& error) {
  if (error) std::cerr << "audio_service_win: " << *error << std::endl;
}

}  // namespace

// static
void AudioServiceWinPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  if (g_registered) return;
  g_registered = true;
  registrar->AddPlugin(
      std::make_unique<AudioServiceWinPlugin>(registrar->messenger()));
}

AudioServiceWinPlugin::AudioServiceWinPlugin(
    flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "audio_service_win",
      &flutter::StandardMethodCodec::GetInstance());

  // Registration runs on the platform thread, which is what the dispatcher
  // and SMTC session are bound to.
  dispatcher_ = PlatformDispatcher::Create();
  if (dispatcher_) {
    session_ = std::make_shared<SmtcSession>(
        dispatcher_, [this](const std::string& event, int64_t position_ms) {
          if (!channel_) return;
          if (event == "seek") {
            channel_->InvokeMethod(
                "onSeek", std::make_unique<EncodableValue>(position_ms));
          } else {
            channel_->InvokeMethod("onButton",
                                   std::make_unique<EncodableValue>(event));
          }
        });
  } else {
    std::cerr << "audio_service_win: media controls disabled "
                 "(could not create dispatcher)"
              << std::endl;
  }

  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleMethodCall(call, std::move(result));
  });
}

AudioServiceWinPlugin::~AudioServiceWinPlugin() {
  channel_->SetMethodCallHandler(nullptr);
  // Session first: it hides the overlay and revokes the SMTC handlers. Then
  // drop any events still queued for it.
  session_.reset();
  if (dispatcher_) dispatcher_->Shutdown();
  dispatcher_.reset();
  g_registered = false;
}

void AudioServiceWinPlugin::HandleMethodCall(
    const flutter::MethodCall<EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const std::string& method = call.method_name();
  const auto* args = std::get_if<EncodableMap>(call.arguments());

  try {
    if (method != "initialize" && method != "setMetadata" &&
        method != "setPlayback" && method != "clear") {
      result->NotImplemented();
      return;
    }
    if (!session_) {
      result->Success();  // Media controls unavailable: silently a no-op.
      return;
    }

    // Looplane patch: SMTC calls are COM calls that can pump window messages. Made
    // here, inside the engine's delivery of this method call, the pump lets other
    // native code (this plugin's queued button events, just_audio's events) send
    // to Flutter re-entrantly, which crashes flutter_windows.dll. So reply now and
    // do the work from the dispatcher's own window message, in call order.
    std::weak_ptr<SmtcSession> weak = session_;
    std::function<void()> work;
    if (method == "initialize") {
      auto app_id = GetString(args, "appId");
      work = [weak, app_id] {
        if (auto s = weak.lock()) s->Initialize(app_id);
      };
    } else if (method == "setMetadata") {
      MediaMetadata metadata;
      metadata.id = GetString(args, "id");
      metadata.title = GetString(args, "title");
      metadata.artist = GetString(args, "artist");
      metadata.album = GetString(args, "album");
      metadata.art_url = GetString(args, "artUrl");
      metadata.art_path = GetString(args, "artPath");
      const int64_t duration_ms = GetInt(args, "durationMs", 0);
      work = [weak, metadata, duration_ms] {
        if (auto s = weak.lock()) Log(s->SetMetadata(metadata, duration_ms));
      };
    } else if (method == "setPlayback") {
      PlaybackInfo info;
      info.status = ToStatus(GetInt(args, "status", 1));
      info.position_ms = GetInt(args, "positionMs", 0);
      info.duration_ms = GetInt(args, "durationMs", 0);
      info.rate = GetDouble(args, "rate", 1.0);
      info.can_play = GetBool(args, "canPlay", true);
      info.can_pause = GetBool(args, "canPause", true);
      info.can_next = GetBool(args, "canNext", true);
      info.can_previous = GetBool(args, "canPrevious", true);
      info.can_stop = GetBool(args, "canStop", false);
      info.can_fast_forward = GetBool(args, "canFastForward", false);
      info.can_rewind = GetBool(args, "canRewind", false);
      work = [weak, info] {
        if (auto s = weak.lock()) Log(s->SetPlayback(info));
      };
    } else {  // clear
      work = [weak] {
        if (auto s = weak.lock()) Log(s->Clear());
      };
    }
    dispatcher_->Post(std::move(work));
    result->Success();
  } catch (const std::exception& e) {
    // Nothing may escape into the Flutter engine.
    result->Error("SMTCError", e.what());
  } catch (...) {
    result->Error("SMTCError", "unknown error");
  }
}

}  // namespace audio_service_win
