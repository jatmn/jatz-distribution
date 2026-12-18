#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-only
# Package jobs run on Ubuntu x64 and allow a limited set of Actions.
set -euo pipefail
version="$(cat .bun-version)"
archive="$(mktemp -d "${RUNNER_TEMP:?}/jatz-bun.XXXXXXXX")"
cd "$archive"
curl --fail --silent --show-error --location --retry 3 \
    "https://github.com/oven-sh/bun/releases/download/bun-v${version}/bun-linux-x64.zip" -o bun.zip
echo "a88270d43012c3dd0bf41f1977af753851c383b179c889ae1dba822c43533b8e  bun.zip" | sha256sum --check
unzip -q bun.zip bun-linux-x64/bun
test "$(bun-linux-x64/bun --version)" = "$version"
echo "$archive/bun-linux-x64" >> "${GITHUB_PATH:?}"
