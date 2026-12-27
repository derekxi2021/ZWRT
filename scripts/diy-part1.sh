#!/bin/bash
# 在 feeds update 之前执行：添加与 derekxi2021/ponwrt 一致的 PassWall2 feeds

set -euo pipefail

if ! grep -q "passwall_packages" feeds.conf.default; then
  echo "src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git" >> feeds.conf.default
fi
if ! grep -q "passwall2" feeds.conf.default; then
  echo "src-git passwall2 https://github.com/Openwrt-Passwall/openwrt-passwall2.git" >> feeds.conf.default
fi
if ! grep -q '^src-git gecoosac ' feeds.conf.default; then
  echo 'src-git gecoosac https://github.com/laipeng668/luci-app-gecoosac.git' >> feeds.conf.default
fi
if ! grep -q '^src-git zmesh ' feeds.conf.default; then
  echo 'src-git zmesh https://github.com/fxfall/zmesh.git' >> feeds.conf.default
fi
