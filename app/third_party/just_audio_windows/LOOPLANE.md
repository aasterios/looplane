# Looplane patch of just_audio_windows 0.2.4

Copied from pub.dev (MIT, Bruno D'Luka and contributors). Changed:

- `windows/player.hpp`: the player is only touched from the platform thread.
  `PlaybackStateChanged` and `CurrentItemChanged` no longer read the playback session
  on the WinRT event thread; they ask for one broadcast on the platform thread
  (repeated asks collapse into one), which reads the state and sends the events.
  Reading the session off the platform thread (inside the event, where Media
  Foundation holds its locks, and in a first version of this patch from a worker
  thread) deadlocked against a method call on the platform thread, and the app froze
  while starting a song.
