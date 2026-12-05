#!/bin/bash
# 在 feeds update 之前执行：添加与 derekxi2021/ponwrt 一致的 PassWall2 feeds

set -euo pipefail

# 修复上游 fxfall/ZWRT 中 fxfall/luci.git 钉死的 commit 失效问题，改为跟踪 openwrt-25.12 分支
sed -i -E 's|^(src-git[[:space:]]+luci[[:space:]]+https://github\.com/fxfall/luci\.git)\^[0-9a-f]+|\1;openwrt-25.12|' feeds.conf.default

if ! grep -q "passwall_packages" feeds.conf.default; then
  echo "src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git" >> feeds.conf.default
fi
if ! grep -q "passwall2" feeds.conf.default; then
  echo "src-git passwall2 https://github.com/Openwrt-Passwall/openwrt-passwall2.git" >> feeds.conf.default
fi
