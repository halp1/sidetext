#!/bin/bash
# Runs parser/OTP and DOM regression tests (no app launch or phone needed).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/build"
xcrun swiftc -module-cache-path "$ROOT/build/ModuleCache" -o "$ROOT/build/parser-tests" \
  "$ROOT/Sources/SideText/OTPExtractor.swift" \
  "$ROOT/Sources/SideText/IncomingMessage.swift" \
  "$ROOT/Sources/SideText/NotificationReadCandidate.swift" \
  "$ROOT/Sources/SideText/PhoneStatusNotifications.swift" \
  "$ROOT/Sources/SideText/WebScripts.swift" \
  "$ROOT/Tests/main.swift"
"$ROOT/build/parser-tests"
node "$ROOT/Tests/mark-read.test.js" "$ROOT/build/parser-tests"
node "$ROOT/Tests/phone-status.test.js" "$ROOT/build/parser-tests"
node "$ROOT/Tests/unread.test.js" "$ROOT/build/parser-tests"
node "$ROOT/Tests/settings.test.js" "$ROOT/build/parser-tests"
node "$ROOT/Tests/fill-reply.test.js" "$ROOT/build/parser-tests"
node "$ROOT/Tests/notification-open.test.js" "$ROOT/build/parser-tests"
