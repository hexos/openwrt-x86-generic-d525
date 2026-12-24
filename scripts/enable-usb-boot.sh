#!/usr/bin/env bash

# 让内核内置 USB 存储驱动，支持「USB 读卡器插 TF 卡启动」。
#
# 原理：OpenWrt x86/generic 内核已内置 USB 主控制器（EHCI/OHCI/UHCI/XHCI）、
# SCSI、BLK_DEV_SD、MMC/SDHCI、EXT4/F2FS，但 CONFIG_USB_STORAGE 默认由
# kmod-usb-storage 以模块形式提供。从 USB 读卡器 / TF 卡启动时，内核在挂载
# rootfs 之前就需要 usb-storage 识别启动盘，而 .ko 模块本身在 rootfs 里，
# 形成先有鸡还是先有蛋的死锁，会卡在启动。
# 因此必须把 CONFIG_USB_STORAGE=y 直接编进内核。
#
# 用法: enable-usb-boot.sh <openwrt-dir>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
[ -n "$OPENWRT_DIR" ] || die "用法: $0 <openwrt-dir>"
need_dir "$OPENWRT_DIR"

KERNEL_CONFIG="$OPENWRT_DIR/target/linux/x86/config-6.18"
if [ ! -f "$KERNEL_CONFIG" ]; then
  # 兼容非 6.18 内核：取 x86 目录下唯一的 config-* 文件
  KERNEL_CONFIG="$(find "$OPENWRT_DIR/target/linux/x86" -maxdepth 1 -type f -name 'config-*' | head -n 1 || true)"
fi
need_file "$KERNEL_CONFIG"

enable_builtin() {
  local opt="$1"
  if grep -qE "^${opt}=" "$KERNEL_CONFIG"; then
    sed -i -E "s|^${opt}=.*|${opt}=y|" "$KERNEL_CONFIG"
  elif grep -qE "^# ${opt} is not set" "$KERNEL_CONFIG"; then
    sed -i -E "s|^# ${opt} is not set|${opt}=y|" "$KERNEL_CONFIG"
  else
    printf '%s=y\n' "$opt" >> "$KERNEL_CONFIG"
  fi
  log "内核内置: ${opt}=y"
}

# USB Mass Storage（USB 读卡器 / U 盘 / TF 卡启动的关键）
enable_builtin CONFIG_USB_STORAGE

# D525 为 USB 2.0 平台，读卡器走 usb-storage 的 BBB 模式最稳；
# UAS 保留为可选模块（kmod-usb-storage-uas），不作为启动依赖，避免老读卡器 UAS 兼容问题。

log "已配置内核内置 USB 存储: ${KERNEL_CONFIG#"$OPENWRT_DIR"/}"
