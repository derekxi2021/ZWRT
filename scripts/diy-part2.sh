#!/bin/bash
# 在 feeds install 之后执行：复用 derekxi2021/ponwrt/diy.sh 的核心修补与定制逻辑

set -euo pipefail

say() { echo ">>> $*"; }
warn() { echo ">>> [警告] $*"; }
die() { echo ">>> [ERROR] $*" >&2; exit 1; }

# 0. 升级 golang feed 到 immortalwrt/packages master (Go 1.27+)
# 解决最新版 xray-core (26.11.9+) 要求 go >= 1.27，而 ZWRT 25.12 自带 go 1.26.11 导致编译失败的问题
say "Upgrading feeds/packages/lang/golang to immortalwrt/packages master (Go 1.27+)..."
rm -rf /tmp/immortalwrt-go feeds/packages/lang/golang package/feeds/packages/golang*
git clone --depth=1 --filter=blob:none --sparse https://github.com/immortalwrt/packages.git /tmp/immortalwrt-go
git -C /tmp/immortalwrt-go sparse-checkout set lang/golang
cp -a /tmp/immortalwrt-go/lang/golang feeds/packages/lang/golang
rm -rf /tmp/immortalwrt-go
./scripts/feeds update -i packages
./scripts/feeds install -f -a -p packages

# 1. 去遮挡：删除 luci feed 自带的旧 passwall / passwall2
say "Removing shadowed passwall copies from luci feed..."
rm -rf feeds/luci/applications/luci-app-passwall2 feeds/luci/applications/luci-app-passwall
rm -rf package/feeds/luci/luci-app-passwall2 package/feeds/luci/luci-app-passwall

# 2. 去遮挡：自动删除 packages feed 中所有与 passwall_packages 同名的旧包（如 xray-core / sing-box / geoview / v2ray-plugin / v2ray-geodata 等）
say "Removing shadowed packages from packages feed that exist in passwall_packages..."
for pkg_dir in feeds/passwall_packages/*; do
  [ -d "$pkg_dir" ] || continue
  pkg_name=$(basename "$pkg_dir")
  rm -rf "feeds/packages/net/${pkg_name}" "package/feeds/packages/${pkg_name}"
done

mapfile -t GEO_DATA_DIRS < <(find feeds package/feeds -name "v2ray-geodata" 2>/dev/null | grep -v "passwall_packages" || true)
for d in "${GEO_DATA_DIRS[@]}"; do
  [ -n "$d" ] && rm -rf "$d"
done

# 3. sing-box Go 编译内存保护（防止 GitHub Actions 内存打爆）
SB_MK="feeds/passwall_packages/sing-box/Makefile"
if [ -f "$SB_MK" ]; then
  sed -i 's/PKG_BUILD_PARALLEL:=1/PKG_BUILD_PARALLEL:=0/' "$SB_MK"
  sed -i 's/^GO_PKG_BUILD_VARS :=/GO_PKG_BUILD_VARS := GOGC=50 /' "$SB_MK" 2>/dev/null || true
  say "sing-box Makefile patched."
fi

# 3.5 修复 rust [host] 在 GitHub Actions 上因 download-ci-llvm=true 导致的构建失败
RUST_MK="feeds/packages/lang/rust/Makefile"
if [ -f "$RUST_MK" ]; then
  sed -i 's/download-ci-llvm=true/download-ci-llvm=false/g' "$RUST_MK"
  say "rust Makefile patched (download-ci-llvm=false)."
fi

# 3.6 修复新版 git/zstd 打包 git 源码 tar.zst 时与 PKG_MIRROR_HASH 不一致的问题（如 lucihttp、csstidy 等）
say "Skipping PKG_MIRROR_HASH for git-sourced packages to avoid tar.zst hash mismatch..."
grep -rl 'PKG_SOURCE_PROTO:=git' feeds/ package/ 2>/dev/null | while read -r mk; do
  if grep -q '^PKG_MIRROR_HASH:=' "$mk"; then
    sed -i 's/^PKG_MIRROR_HASH:=.*/PKG_MIRROR_HASH:=skip/' "$mk"
  fi
done

# 4. passwall2 dns-in 补丁 (tunnel -> dokodemo-door)
UTIL_XRAY=$(find feeds/passwall2 -name "util_xray.lua" 2>/dev/null | head -1 || true)
if [ -n "$UTIL_XRAY" ] && [ -f "$UTIL_XRAY" ]; then
  DNSIN_TAGS=$(grep -nE "tag[[:space:]]*=[[:space:]]*[\"']dns-in[\"']" "$UTIL_XRAY" | cut -d: -f1 || true)
  DNSIN_COUNT=$(printf '%s\n' "$DNSIN_TAGS" | grep -c . || true)
  if [ "$DNSIN_COUNT" -eq 1 ]; then
    DNSIN_LINE=$(printf '%s\n' "$DNSIN_TAGS" | head -n1)
    if ! sed -n "1,${DNSIN_LINE}p" "$UTIL_XRAY" | grep -q "dokodemo-door"; then
      start=$(( DNSIN_LINE - 8 ))
      [ "$start" -lt 1 ] && start=1
      patch_line=""
      for ((n=DNSIN_LINE; n>=start; n--)); do
        if sed -n "${n}p" "$UTIL_XRAY" | grep -qE 'protocol[[:space:]]*=[[:space:]]*["'"'"']tunnel["'"'"']'; then
          patch_line=$n
        fi
      done
      if [ -n "$patch_line" ]; then
        sed -i "${patch_line}s/[\"']tunnel[\"']/\"dokodemo-door\"/" "$UTIL_XRAY"
        say "passwall2 dns-in protocol patched at line ${patch_line}."
      fi
    fi
  fi
fi

# 5. 重装 passwall2 与 passwall_packages feeds 并清理可能复活的旧包
./scripts/feeds install -f -a -p passwall2
./scripts/feeds install -f -a -p passwall_packages

mapfile -t GEO_STRAGGLERS < <(find package/feeds -name "v2ray-geodata" 2>/dev/null | grep -v "passwall_packages" || true)
for d in "${GEO_STRAGGLERS[@]}"; do
  [ -n "$d" ] && rm -rf "$d"
done
for pkg_dir in feeds/passwall_packages/*; do
  [ -d "$pkg_dir" ] || continue
  pkg_name=$(basename "$pkg_dir")
  rm -rf "package/feeds/packages/${pkg_name}"
done

# 6. PassWall2 GOMEMLIMIT=100MiB（512MB 内存机型防 OOM）
PW2_INIT=$(find feeds/passwall2 -path '*root/etc/init.d/passwall2' 2>/dev/null | head -1 || true)
if [ -n "$PW2_INIT" ] && ! grep -q "GOMEMLIMIT" "$PW2_INIT"; then
  sed -i '1a export GOMEMLIMIT=100MiB' "$PW2_INIT"
  say "GOMEMLIMIT=100MiB added to $PW2_INIT"
fi

# 7. 集成温度监控插件 luci-app-temp-status
if [ ! -d "package/luci-app-temp-status" ]; then
  git clone --depth 1 https://github.com/gSpotx2f/luci-app-temp-status.git package/luci-app-temp-status
  say "luci-app-temp-status cloned."
fi

# 8. 基础系统定制（主机名与上海时区）
sed -i 's/ImmortalWrt/ZWRT/g' package/base-files/files/bin/config_generate 2>/dev/null || true
sed -i "s/'UTC'/'CST-8'\n\t\tset system.@system[-1].zonename='Asia\/Shanghai'/g" package/base-files/files/bin/config_generate 2>/dev/null || true

# 9. 清理可能残缺的 tailscale/netlink 模块缓存并打印 Go / tailscale 诊断信息
say "Cleaning potentially corrupted tailscale/netlink module cache..."
rm -rf dl/go-mod-cache/github.com/tailscale/netlink* \
       /home/runner/go-mod-cache/github.com/tailscale/netlink* \
       build_dir/*/tailscale-* \
       staging_dir/target-*/pkginfo/tailscale* 2>/dev/null || true

if command -v go >/dev/null 2>&1; then
  say "Go version: $(go version)"
  say "Go env: GOOS=$(go env GOOS 2>/dev/null || true) GOARCH=$(go env GOARCH 2>/dev/null || true) GOMODCACHE=$(go env GOMODCACHE 2>/dev/null || true)"
fi

if [ -f feeds/packages/net/tailscale/Makefile ]; then
  say "Tailscale Makefile key lines:"
  grep -nE "PKG_VERSION|GO_PKG|GOOS|GOARCH|netlink" feeds/packages/net/tailscale/Makefile || true
fi

# gecoosac feed 断言 + zmesh 默认关（ZWRT 核心自带 package/fxfall/zmesh，LuCI 手动开）
[ -f package/feeds/gecoosac/luci-app-gecoosac/Makefile ] || { echo "ERROR: gecoosac feed not installed"; exit 1; }
[ -f package/fxfall/zmesh/luci-app-zmesh/Makefile ] || { echo "ERROR: core zmesh not found"; exit 1; }
sed -i "s/option enabled '1'/option enabled '0'/" package/fxfall/zmesh/zmesh/files/zmesh.config
grep -q "option enabled '1'" package/fxfall/zmesh/zmesh/files/zmesh.config && { echo "ERROR: zmesh default-off patch failed"; exit 1; }

# 恢复 PassWall2 NaiveProxy 节点类型（上游 2026-08-16 commit 0b0e8ccf 删除，
# 理由是 sing-box 已支持 naive，但 feed 的 sing-box 无 with_naive_outbound 标签，
# 界面里实际用不了，故把旧 naive 核心类型恢复回来）
PW2_LUCI="feeds/passwall2/luci-app-passwall2"
if [ -d "$PW2_LUCI" ]; then
  # 1) 节点类型表单
  cat > "$PW2_LUCI/luasrc/model/cbi/passwall2/client/type/6_naive.lua" << 'LUAEOF'
if not api.is_finded("naive") then
	return
end

-- [[ Naive ]]
local m, s1 = ...
local type_name = "Naiveproxy"

s1.fields["type"]:value(type_name, "NaiveProxy")

if s1.val["type"] ~= type_name then
	return
end

local s = NamedSection(m, arg[1], "server")
s.type_name = type_name
s.option_prefix = "naive_"

o = s:option(ListValue, "protocol", translate("Protocol"))
o:value("https", translate("HTTPS"))
o:value("quic", translate("QUIC"))

o = s:option(Value, "address", translate("Address (Support Domain Name)"))

o = s:option(Value, "port", translate("Port"))
o.datatype = "port"

o = s:option(Value, "username", translate("Username"))

o = s:option(Value, "password", translate("Password"))
o.password = true

api.type_cbi_section(s1, s)
LUAEOF

  # 2) 配置生成工具
  cat > "$PW2_LUCI/luasrc/passwall2/util_naiveproxy.lua" << 'LUAEOF'
module("luci.passwall2.util_navieproxy", package.seeall)
local api = require "luci.passwall2.api"
local jsonc = api.jsonc

function gen_config(var)
	local node_id = var["node"]
	if not node_id then
		print("node Cannot be empty!")
		return
	end
	local node = api.uci_get_c(node_id)
	local run_type = var["run_type"]
	local local_addr = var["local_addr"]
	local local_port = var["local_port"]
	local server_host = var["server_host"] or (node.address or ""):lower()
	local server_port = var["server_port"] or node.port

	if api.is_ipv6(server_host) then
		server_host = api.get_ipv6_full(server_host)
	end
	local server = server_host .. ":" .. server_port

	local config = {
		listen = run_type .. "://" .. local_addr .. ":" .. local_port,
		proxy = node.protocol .. "://" .. node.username .. ":" .. node.password .. "@" .. server
	}

	return jsonc.stringify(config, 1)
end

_G.gen_config = gen_config

if arg[1] then
	local func =_G[arg[1]]
	if func then
		local var = nil
		if arg[2] then
			var = jsonc.parse(arg[2])
		end
		print(func(var))
	end
end
LUAEOF

  # 3) app.sh: 注册 util 并恢复 naiveproxy 运行分支
  APP_SH="$PW2_LUCI/root/usr/share/passwall2/app.sh"
  if [ -f "$APP_SH" ] && ! grep -q "UTIL_NAIVE" "$APP_SH"; then
    sed -i '/^UTIL_XRAY=/a UTIL_NAIVE=$LUA_UTIL_PATH/util_naiveproxy.lua' "$APP_SH"
    python3 - "$APP_SH" << 'PYEOF'
import sys
path = sys.argv[1]
src = open(path, encoding="utf-8").read()
branch = """\tnaiveproxy)
\t\tjson_add_string "local_addr" "${bind}"
\t\tjson_add_string "local_port" "${socks_port}"
\t\tjson_add_string "run_type" "socks"
\t\tlocal _json_arg="$(json_dump)"
\t\tlua $UTIL_NAIVE gen_config "${_json_arg}" > $config_file
\t\t[ -z "$no_run" ] && ln_run ${QUEUE_RUN} "$(first_type naive)" naive $log_file "$config_file"
\t;;
"""
marker = "\tssr)\n"
assert marker in src, "ssr branch not found in app.sh"
src = src.replace(marker, branch + marker, 1)
open(path, "w", encoding="utf-8").write(src)
print("app.sh naiveproxy branch restored")
PYEOF
  fi
  say "Restored PassWall2 NaiveProxy node type."
fi

say "diy-part2.sh 执行完毕。"
