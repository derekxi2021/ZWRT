# ZWRT 云编译仓库 (GitHub Actions)

基于 [`fxfall/ZWRT`](https://github.com/fxfall/ZWRT) 的自动化云编译模板，默认针对 **中兴 G7615 V1** 优化，可选一键集成 **PassWall2 + Xray**。

## 目录结构

```text
.
├── .github/workflows/build-zwrt.yml  # GitHub Actions 编译工作流
├── configs/g7615.config              # 基础软件包配置
└── scripts/
    ├── diy-part1.sh                  # feeds 源配置（默认添加 PassWall2）
    └── diy-part2.sh                  # 固件自定义（主机名、时区、默认 IP 等）
```

## 使用方法

1. 在 GitHub 上新建一个仓库（建议设为 Public 或 Private 均可），将本目录推送上去：
   ```bash
   git init
   git add .
   git commit -m "init zwrt cloud build"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
2. 进入 GitHub 仓库的 **Actions** -> **Build ZWRT Firmware** -> 点击 **Run workflow**。
3. 参数说明：
   * `device`：默认 `g7615`（工作流会自动从上游 `target/linux/` 匹配对应机型配置；如果想完全使用自己的 `.config`，选 `custom`）。
   * `enable_passwall2`：默认 `true`，自动拉取并勾选 `luci-app-passwall2` + `xray-core`。
   * `ssh_menuconfig`：默认 `false`；设为 `true` 会在编译前通过 `tmate` 开启 SSH 会话，方便你远程执行 `cd zwrt && make menuconfig` 手动微调配置。
   * `upload_release`：默认 `true`，编译完成后自动将固件（`.itb` / `.bin` / `sha256sums`）和最终 `.config` 发布到 Releases。

## 注意事项

* 目前上游 `fxfall/ZWRT` 针对 **G7615** 处于过渡阶段，编译产物可能仅包含 `initramfs.itb`（内存启动镜像），待上游开放 `sysupgrade.bin` 后会自动一并打包输出。
* 刷机前请务必备份原厂固件及光校准/无线校准分区。
