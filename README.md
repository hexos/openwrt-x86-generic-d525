# OpenWrt x86（32 位）全自动构建

基于 GitHub Actions 的 **OpenWrt x86/generic（32 位 i686）** 全源码编译方案，沿用 `87sx` 的软件栈与脚本体系，针对 Intel Atom **D525** 等 32 位老工控机 / 软路由定制，已集成 D525 时代及更早的经典老网卡驱动。

> **目标平台是 32 位 `x86/generic`（`ARCH:=i386`、`CPU_TYPE:=pentium4`）**。产出的镜像为 `openwrt-x86-generic-generic-squashfs-combined.img.gz` / `...-ext4-combined.img.gz` / `...-rootfs.tar.gz`。

## 内置软件栈

| 类别 | 内容 |
| --- | --- |
| 管理界面 | LuCI + 中文 + `argon` 主题 + `ttyd` 网页终端 |
| 代理 | `momo`（nftables 透明代理）+ `sing-box` 内核 |
| DNS | `MosDNS` + `geo2txt` + `v2ray-geoip` / `v2ray-geosite` + `dnsmasq-full` |
| 网络 | `firewall4` / `nftables`、BBR、eBPF / CGROUP / XDP |
| 网卡驱动 | **老网卡**：Intel e100(8255x)、Broadcom b44(BCM4401)、3Com 3c59x、AMD pcnet32、NS natsemi、DEC tulip、NE2000 PCI、SiS 900/190、DM9000；**千兆/新网卡**：Intel e1000/e1000e/igb/igc/ixgbe/i40e/iavf/ice、Realtek r8169(覆盖 RTL8111/8168/8125/8126)、Atheros atl1/1c/1e/2/alx、VIA、Marvell sky2/skge、Broadcom bnx2/tg3、Mellanox；**虚拟网卡**：virtio-net/vmxnet3/ena；**USB 网卡**：RTL8150/8152、ASIX、Pegasus、Kaweth、MCS7830 等；以及常见 PHY 模块 |
| 存储 | SATA / NVMe / ext4 / f2fs / exfat / vfat / block-mount |
| 无线 | 默认关闭（32 位软路由多为纯有线），需要时在 `profiles/x86-generic/packages.txt` 取消注释 |

> 说明：主线 `kmod-r8169` 已统一支持 RTL8111/8168/8411/8125/8126，**不包含** Realtek 独立的 `kmod-r8168` / `kmod-r8125` 驱动（后者常与内核版本冲突）。若你的 8125 网卡在 r8169 下工作不理想，可再单独引入第三方源。

## 目录结构

```
.github/workflows/build-openwrt-x86.yml   # 主构建工作流
profiles/x86-generic/target.config        # 32 位 x86/generic 目标与镜像格式
profiles/x86-generic/packages.txt         # 软件包清单（含网卡驱动）
configs/custom.config                     # 原始 Kconfig 覆盖
feeds/                                    # 第三方源码包与 feeds
files/                                    # rootfs overlay（覆盖到固件 /）
scripts/                                  # 构建辅助脚本
```

## 触发方式

- **定时**：每周一 03:00（北京时间）自动编译最新 OpenWrt `main`。
- **手动**：Actions → 编译 OpenWrt x86（32 位）固件 → Run workflow，可配置 OpenWrt 版本、`extra_packages`、`extra_config`、`extra_feeds`、是否发 Release 等。

构建完成后产物在 Artifacts，并默认发布为 prerelease。`openwrt-x86-generic-generic-squashfs-combined.img.gz` 可直接用 `dd` 或 Rufus/Etcher 写入硬盘/U 盘启动。

## 推送到 GitHub 并启用

```bash
cd openwrt-x86-actions
git init -b main
git add .
git commit -m "init: openwrt x86 generic 32-bit auto build"
git remote add origin https://github.com/<你的账号>/<仓库名>.git
git push -u origin main
```

推送后到仓库 **Actions** 页启用工作流，点 **Run workflow** 触发首次构建（首次约 1~3 小时，之后靠 `dl` + `ccache` 缓存大幅提速）。

## 如何用 G 盘镜像校准配置

G 盘那块是刷好后的 32 位 OpenWrt 完整系统盘，Windows 无法直接挂载其 Linux 分区。要按它精准还原软件清单与默认配置，任选一种方式把信息导出到本仓库：

1. **最简单**：把该盘插到 Linux 机器，或启动固件后 SSH 进去，导出已装包清单：
   ```sh
   opkg list-installed | awk '{print $1}' | sort > installed.txt
   ```
   对照 `installed.txt` 增删 `profiles/x86-generic/packages.txt`。
2. **导出默认配置**：把 `/etc/config/` 整个目录拷到本仓库 `files/etc/config/`，构建时会自动覆盖进固件（本地 `files/` 优先级最高）。
3. **整盘镜像**：在 Linux 下 `dd if=/dev/sdX of=g-disk.img` 得到镜像后放进来，可解包提取分区内容。

也可在 workflow 的 `custom_config_repo` 里填一个私人配置仓库地址，构建时自动拉取并合并 `/etc/config`（配合 `CUSTOM_CONFIG_TOKEN` 支持私有仓库）。

## 32 位注意事项

- Go 系软件（`sing-box` / `mosdns`）在 32 位下编译与运行更吃内存，`CONFIG_TARGET_ROOTFS_PARTSIZE=1024` 已给 rootfs 留足空间；若编译期 OOM，可在 workflow 里减少并行度或裁剪无线/部分网卡驱动。
- **已开启 BTF/eBPF 完整调试**：`configs/custom.config` 启用了 `CONFIG_KERNEL_DEBUG_INFO` + `CONFIG_KERNEL_DEBUG_INFO_BTF` + `CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES` + `BPF_EVENTS` / `CGROUP_BPF` / `XDP_SOCKETS` / `PROBE_EVENTS_BTF_ARGS` / `FTRACE` / `KPROBES` 等，并关闭 `DEBUG_INFO_REDUCED`。Linux 6.18 的 `DEBUG_INFO_BTF` 无 `64BIT` 依赖（仅排除 HEXAGON），32 位 x86 支持；OpenWrt 会自动 `select DWARVES` 构建 pahole 生成 `.BTF`。BTF 会增大内核与模块体积（调试信息），vmlinux 约增大数 MB，但运行时镜像（squashfs）影响有限，可用 `bpftool-full` 做 CO-RE 调试与 BPF 程序开发。
- D525 若从 **CF 卡 / 小容量电子盘** 启动，`profiles/x86-generic/target.config` 的 `CONFIG_TARGET_ROOTFS_PARTSIZE=1024` 可按盘容量下调（如 512 或 256），combined 镜像的 rootfs 分区会随之缩小；用 `squashfs-combined.img.gz` 写盘即可（legacy BIOS + GRUB，无需 UEFI）。

## 读卡器插 TF 卡启动（已支持）

`scripts/enable-usb-boot.sh` 会把 `CONFIG_USB_STORAGE=y` **编译进内核**，解决从 USB 读卡器 / TF 卡启动时「挂载 rootfs 需要 usb-storage，但驱动模块又在 rootfs 里」的死锁。此外内核已默认内置 USB 主控制器（EHCI/OHCI/UHCI/XHCI）、SCSI、`BLK_DEV_SD`、MMC/SDHCI、EXT4/F2FS。

启动步骤：

1. 用 `openwrt-x86-generic-generic-squashfs-combined.img.gz` 解压得到 `.img`，用 Win32DiskImager / Etcher / `dd` 写入 TF 卡（建议 ≥ 4GB、Class 10 以上）。
2. TF 卡插进 USB 读卡器，接到 D525 的 USB 口，BIOS 里选择从该 USB 设备启动（legacy BIOS + GRUB，无需 UEFI）。
3. GRUB 的 `rootwait` 会等待 USB 枚举完成后挂载 rootfs。

> 提示：D525 只有 USB 2.0，读卡器走 `usb-storage` 的 BBB 模式最稳；UAS 保留为可选模块，若某高速读卡器在 UAS 下异常，可加启动参数 `usb-storage.quirks=<VID:PID>:u` 强制回退 BBB。若 BIOS 不支持从 USB 启动，可改用 IDE/CF 卡或把 GRUB 写进板载存储再 chainload 到 TF 卡。
