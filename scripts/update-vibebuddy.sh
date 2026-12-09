#!/usr/bin/env bash
# Points Casks/vibebuddy.rb at the latest VibeBuddy release: its version and the DMGs' sha256.
# Releases ship an Apple silicon DMG and, from the release after 0.6.7, an Intel one. The cask covers Intel only when
# the release has its DMG, so it never points at a file that doesn't exist. The same release lowers the minimum macOS
# from 14 to 13, so the Intel DMG's presence also decides that.
# Reads the release through the GitHub API (gh), so it needs no download. Prints the version it wrote.
set -euo pipefail

repo="second-state/vibebuddy"
cask="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/Casks/vibebuddy.rb"

tag="$(gh release view --repo "${repo}" --json tagName --jq .tagName)"
version="${tag#v}"
assets="$(gh api "repos/${repo}/releases/tags/${tag}" --jq '.assets[] | "\(.name) \(.digest)"')"
digest() { awk -v name="VibeBuddy-${tag}-$1.dmg" '$1 == name { print $2 }' <<< "${assets}"; }
arm="$(digest arm64)"
intel="$(digest x86_64)"
[[ "${arm}" == sha256:* ]] || { echo "no arm64 DMG with a digest in ${tag}" >&2; exit 1; }

if [[ "${intel}" == sha256:* ]]; then
  arch_lines='  arch arm: "arm64", intel: "x86_64"

'
  sha_line="sha256 arm:   \"${arm#sha256:}\",
         intel: \"${intel#sha256:}\""
  dmg='#{arch}'
  arch_dependency=""
  macos="ventura"
else
  arch_lines=""
  sha_line="sha256 \"${arm#sha256:}\""
  dmg="arm64"
  arch_dependency="  depends_on arch: :arm64
"
  macos="sonoma"
fi

cat > "${cask}" <<CASK
cask "vibebuddy" do
${arch_lines}  version "${version}"
  ${sha_line}

  url "https://github.com/${repo}/releases/download/v#{version}/VibeBuddy-v#{version}-${dmg}.dmg"
  name "VibeBuddy"
  desc "Desk companion that announces what your AI coding agents are doing"
  homepage "https://github.com/${repo}"

  livecheck do
    url :url
    strategy :github_latest
  end

  # The app updates itself with Sparkle.
  auto_updates true
${arch_dependency}  depends_on macos: :${macos}

  app "VibeBuddy.app"

  uninstall quit: "com.vibebuddy.app"

  zap trash: [
    "~/Library/Application Support/VibeBuddy",
    "~/Library/Caches/com.vibebuddy.app",
    "~/Library/HTTPStorages/com.vibebuddy.app",
    "~/Library/Logs/VibeBuddy",
    "~/Library/Preferences/com.vibebuddy.app.plist",
  ]

  caveats <<~EOS
    Remove VibeBuddy's hooks from your agents (Settings > Agents > Remove) before uninstalling.
  EOS
end
CASK
echo "${version}"
