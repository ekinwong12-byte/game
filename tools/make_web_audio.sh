#!/bin/sh
# Converts the synthesized OGG sources in audio/ to the WAV files the game plays.
# WAV is used everywhere because on the web Godot can only play WAV with Sample playback
# (played by the browser itself, so it never stutters at low frame rates); OGG would fall
# back to Stream playback, which goes silent when the frame rate drops.
# Music is stored mono 32 kHz and everything is QOA-compressed on import, so the download
# stays about the same size as the OGGs. Run after tools/make_audio.py or tools/make_music.py:
#   sh tools/make_web_audio.sh && godot --headless --import
set -e
cd "$(dirname "$0")/.."
for f in audio/*.ogg; do
	n=$(basename "$f" .ogg)
	case "$n" in
		chill_bistro|music_*) ffmpeg -loglevel error -y -i "$f" -ac 1 -ar 32000 -c:a pcm_s16le "audio/$n.wav" ;;
		*) ffmpeg -loglevel error -y -i "$f" -c:a pcm_s16le "audio/$n.wav" ;;
	esac
done
echo "converted $(ls audio/*.ogg | wc -l) sounds to WAV"
