#!/usr/bin/env bash
# Workflow: an agent picks up the Tuist Gradle plugin (Kotlin) and builds it from a fresh clone.
# Timed: shallow clone of the plugin's directory, then `./gradlew assemble` with an empty Gradle
# home (the wrapper downloads Gradle and every dependency). No build cache, local or remote.
# Untimed setup: a Temurin JDK 21, the same build on both sides.
# Usage: gradle-plugin.sh <label>
source "$(dirname "$0")/common.sh"
label="$1"; RESULTS="$OUT/gradle-plugin-$label.txt"; : > "$RESULTS"
REPO=https://github.com/tuist/tuist
SHA=e616531606df6607c6605d7fa53e19f79ac4be47
JDK_URL=https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.9%2B10/OpenJDK21U-jdk_x64_linux_hotspot_21.0.9_10.tar.gz

if [ ! -x "$W/jdk/bin/java" ]; then
  mkdir -p "$W/jdk" && curl -fsSL "$JDK_URL" | tar -xz -C "$W/jdk" --strip-components=1
fi
export JAVA_HOME="$W/jdk" PATH="$W/jdk/bin:$PATH"
unset TUIST_CACHE_ENDPOINT TUIST_URL TUIST_TOKEN
export GRADLE_USER_HOME="$W/gradle-home"
rm -rf "$W/tuist" "$GRADLE_USER_HOME"; pkill -f GradleDaemon 2>/dev/null; sleep 1

limit_to_medium
machine_line | tee -a "$RESULTS"
total_s=$(date +%s.%N)
clone() {
  git init -q "$W/tuist" && cd "$W/tuist" && git remote add origin "$REPO" &&
  git sparse-checkout set gradle &&
  git fetch -q --depth 1 --filter=blob:none origin "$SHA" && git checkout -q FETCH_HEAD
}
step clone clone
cd "$W/tuist/gradle"
step assemble ./gradlew assemble --no-build-cache --no-configuration-cache --console=plain
total=$(awk "BEGIN{printf \"%.1f\", $(date +%s.%N) - $total_s}")
printf '\033[1;33mTOTAL %ss\033[0m\n' "$total"; echo "TOTAL $total" >> "$RESULTS"
./gradlew --stop >/dev/null 2>&1
