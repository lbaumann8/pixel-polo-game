---
name: pp-marketing-footage
description: Record Pixel Polo gameplay or scene footage for marketing (trailers, store videos, social clips, GIFs) at crisp pixel-perfect quality. Use when asked for video, a GIF, a clip or recording.
---

# Marketing footage

- `tools/record.sh [res://scene.tscn] [seconds] [name]` → `marketing/captures/<name>.mp4` (1440x810, 30 fps,
  H.264, nearest-neighbour) + `<name>.gif` (480x270 preview). Empty scene = the main scene (title).
  Movie Maker renders every frame (no dropped frames, smooth on any machine), lossless PNG frames, audio included.
- Gameplay moments: build a small sandbox scene that sets up the moment (teams, positions, a scripted
  play), or drive the game with the agent bridge while recording with macOS screen capture for longer takes.
- Vertical (9:16) for social: `ffmpeg -i in.mp4 -vf "crop=ih*9/16:ih,scale=1080:1920:flags=neighbor" out.mp4`.
- Existing trailer projects: `marketing/` (HyperFrames compositions); MP4s are git-ignored, so keep sources.
- Check a few frames (`ffmpeg -ss T -i clip.mp4 -frames:v 1 f.png`) for blur or tearing before handing off.
