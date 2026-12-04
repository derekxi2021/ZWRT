# ZWRT 云编译仓库 (GitHub Actions)

基于 [`fxfall/ZWRT`](https://github.com/fxfall/ZWRT) 的自动化云编译仓库，应用层与修补脚本对齐 `derekxi2021/ponwrt`（`jzhou-release.yml` + `diy.sh` + `release.config`）。

## 核心特性

* **双路矩阵编译（`zx279132` + `zx279133`）**：
  * **`zx279132`（四核，G7615 V1）**：自动开启整套 **ARMv8 Crypto Extensions**（`AES_ARM64_CE` / `SHA1/SHA2_ARM64_CE` 等，与 `an7583.config` 一致）。
  * **`zx279133`（双核全机型）**：保持默认内核加密配置，自动全量编译所有双核机型。
* **应用配置与 `ponwrt` 对齐**：
  * 集成 `Openwrt-Passwall` 官方最新源的 **PassWall2 + Xray + Sing-box**、Argon 主题、DDNS、UPnP、ttyd、ZeroTier、WireGuard、CAKE、BBR、温度监控（`luci-app-temp-status`）等。
  * 复用 `ponwrt/diy.sh` 的全部实战修补：去遮挡（`luci-app-passwall2` / `xray-core` / `sing-box` / `v2ray-geodata`）、`dns-in` 补丁、`GOMEMLIMIT=100MiB` 防 OOM、`sing-box` 编译内存保护。
* **构建缓存加速**：内置 `dl`、`ccache`、`go-build` 三层 GitHub Actions 缓存。

## 目录结构

```text
.
├── .github/workflows/build-zwrt.yml  # GitHub Actions 矩阵编译与 Release 工作流
├── configs/
│   ├── common.config                 # 通用应用与网络配置（对齐 ponwrt）
│   └── zx279132-crypto.config        # ZX279132 (G7615 V1) 专属 ARMv8 Crypto Extensions 配置
└── scripts/
    ├── diy-part1.sh                  # 添加 PassWall2 feeds
    └── diy-part2.sh                  # 对齐 ponwrt/diy.sh 的去遮挡与补丁脚本
```

## 使用方法

进入 GitHub 仓库的 **Actions** -> **Build ZWRT Firmware** -> **Run workflow**：
* `build_profile`：默认 `all`（同时编译 `zx279132` 和 `zx279133` 并汇总发布到同一个 Release）；也可单独选 `zx279132` 或 `zx279133`。
* `ssh_menuconfig`：默认 `false`；如需手动 `make menuconfig` 调整，设为 `true` 即可通过 `tmate` SSH 接入。
