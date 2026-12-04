#!/bin/bash
# 在 feeds update 之前执行，用于添加第三方软件源

set -e

if [ "${ENABLE_PASSWALL2:-true}" = "true" ]; then
  echo "Adding PassWall2 feeds..."
  if ! grep -q "passwall_packages" feeds.conf.default; then
    echo "src-git passwall_packages https://github.com/xiaorouji/openwrt-passwall-packages.git;main" >> feeds.conf.default
  fi
  if ! grep -q "passwall2" feeds.conf.default; then
    echo "src-git passwall2 https://github.com/xiaorouji/openwrt-passwall2.git;main" >> feeds.conf.default
  fi
fi
