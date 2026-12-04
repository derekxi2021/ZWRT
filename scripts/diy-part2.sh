#!/bin/bash
# 在 feeds install 与 defconfig 之后执行，用于自定义默认配置

set -e

# 1. 修改默认后台 IP（如需修改为其他网段，取消注释并修改）
# sed -i 's/192.168.1.1/192.168.2.1/g' package/base-files/files/bin/config_generate

# 2. 修改默认主机名
sed -i 's/ImmortalWrt/ZWRT/g' package/base-files/files/bin/config_generate

# 3. 修改默认时区为上海
sed -i "s/'UTC'/'CST-8'\n\t\tset system.@system[-1].zonename='Asia\/Shanghai'/g" package/base-files/files/bin/config_generate
