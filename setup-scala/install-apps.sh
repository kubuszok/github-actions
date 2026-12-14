#!/usr/bin/env bash
# Installs coursier apps (APPS, e.g. "sbt scala-cli:1.19.0") into ~/cs/bin, looking their versions
# up on the Maven Central mirror (MIRROR) only.
#
# `cs install <app>` reads the version list from every repository in the app's descriptor and
# merges them, and the coursier/apps descriptors name only `central`, so passing the mirror with -r
# still sends that request to repo1.maven.org, which answers CI runners with HTTP 429. So this
# fetches the descriptors (from the coursier/apps main, then contrib, channel), points their
# repositories at the mirror alone and installs from that local channel. The binaries themselves are
# mostly prebuilt launchers from GitHub releases. If anything in that fails, it falls back to a
# plain `cs install --contrib -r MIRROR`, which can reach repo1.
set -euo pipefail

read -r -a apps <<< "${APPS:-}"
(( ${#apps[@]} )) || { echo "No apps to install."; exit 0; }

mirror="${MIRROR%/}"
bin_dir="$HOME/cs/bin"
work="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/setup-scala-channel"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    bin_dir="$(cygpath -w "$bin_dir")"
    work="$(cygpath -u "$work")" ;;
esac
mkdir -p "$work"
echo "COURSIER_BIN_DIR=$bin_dir" >> "$GITHUB_ENV"
echo "$bin_dir" >> "$GITHUB_PATH"

base=https://raw.githubusercontent.com/coursier/apps/main
channel="$work/channel.json"
mirror_only() {
  echo '{}' > "$channel"
  for app in "${apps[@]}"; do
    name="${app%%:*}"
    curl -fsSL --retry 3 "$base/apps/resources/$name.json" -o "$work/$name.json" 2>/dev/null ||
      curl -fsSL --retry 3 "$base/apps-contrib/resources/$name.json" -o "$work/$name.json" || return 1
    jq --arg n "$name" --arg m "$mirror" --slurpfile d "$work/$name.json" \
      '.[$n] = ($d[0] | .repositories = [$m])' "$channel" > "$channel.tmp"
    mv "$channel.tmp" "$channel"
  done
  url="$channel"
  command -v cygpath > /dev/null && url="/$(cygpath -m "$channel")"
  cs install --install-dir "$bin_dir" --default-channels=false --channel "file://$url" "${apps[@]}"
}

if mirror_only; then
  echo "Installed ${apps[*]} with versions from $mirror."
else
  echo "::warning::Installing ${apps[*]} from the Maven Central mirror failed; retrying with the default channels, which may reach repo1.maven.org."
  cs install --install-dir "$bin_dir" --contrib -r "$mirror/" "${apps[@]}"
fi
