#!/bin/bash
#
# run_self_test.sh
# LyricBar 模块 2–7 独立自测脚本
#
# 用法：
#   Scripts/run_self_test.sh [输出日志路径] [自测参数...]
# 示例：
#   Scripts/run_self_test.sh docs/logs/self-test-2026-12-19.log
#   Scripts/run_self_test.sh /tmp/scan.log 3 --reuse-fixtures   # 只跑扫描/歌单
#
# 说明：自测程序使用 -O 编译。本机 Swift 5.9.2 在 -Onone 下运行
# “@main async + 主线程隔离 + 元组 map/Dictionary” 组合时会出现静默挂起，
# 与业务代码无关，-O 下全部正常（详见 docs/模块2-4开发日志.md）。
#

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="/tmp/LyricBarSelfTestBuild"
LOG_DIR="$ROOT/docs/logs"
LOG_FILE="${1:-$LOG_DIR/self-test-latest.log}"
shift $(( $# > 0 ? 1 : 0 ))

mkdir -p "$BUILD_DIR" "$LOG_DIR"

echo "== 编译自测程序 =="
swiftc \
  -target x86_64-apple-macos13.0 \
  -swift-version 5 \
  -parse-as-library \
  -O \
  -o "$BUILD_DIR/LyricBarSelfTest" \
  "$ROOT/LyricBar/App/AppModule.swift" \
  "$ROOT/LyricBar/Models/Track.swift" \
  "$ROOT/LyricBar/Modules/Playback/PlaybackModule.swift" \
  "$ROOT/LyricBar/Modules/Playback/SystemVolumeController.swift" \
  "$ROOT/LyricBar/Modules/Playlist/MusicLibraryScanner.swift" \
  "$ROOT/LyricBar/Modules/Playlist/PlaylistModule.swift" \
  "$ROOT/LyricBar/Modules/Lyrics/LRCParser.swift" \
  "$ROOT/LyricBar/Modules/Lyrics/LyricsModule.swift" \
  "$ROOT/LyricBar/Modules/StatusBar/StatusBarTextFormatter.swift" \
  "$ROOT/LyricBar/Modules/MediaCenter/MediaCenterModule.swift" \
  "$ROOT/LyricBar/Modules/Settings/SettingsModule.swift" \
  "$ROOT/LyricBar/Modules/Settings/SettingsWindowController.swift" \
  "$ROOT/Scripts/SelfTest/SelfTestMain.swift" \
  -framework AVFoundation \
  -framework CoreAudio \
  -framework AppKit \
  -framework MediaPlayer \
  -framework Foundation

echo "== 运行自测 =="
"$BUILD_DIR/LyricBarSelfTest" "$@" > "$LOG_FILE" 2>&1 &
TEST_PID=$!
( sleep "${SELFTEST_TIMEOUT:-90}"; kill -9 "$TEST_PID" 2>/dev/null ) &
WATCHDOG_PID=$!

set +e
wait "$TEST_PID"
STATUS=$?
set -e
kill "$WATCHDOG_PID" 2>/dev/null || true
pkill -P "$WATCHDOG_PID" 2>/dev/null || true

cat "$LOG_FILE"
echo "日志已保存：$LOG_FILE"
exit "$STATUS"