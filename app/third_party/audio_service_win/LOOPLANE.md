# Looplane patch of audio_service_win 0.1.0

Copied from pub.dev (MIT, Hemant KArya). Changed:

- `windows/audio_service_win_plugin.cpp`: `initialize`, `setMetadata`, `setPlayback`
  and `clear` reply at once and run their SMTC work on the plugin's dispatcher, in call
  order. SMTC calls are COM calls that can pump window messages; made inside the
  engine's delivery of a method call, the pump let native events reach Flutter
  re-entrantly, and `flutter_windows.dll` crashed (access violation at +0x15eaf).
- `windows/platform_dispatcher.*`: `Drain` never runs inside itself; a wake-up that
  arrives during a task is posted again for later.
