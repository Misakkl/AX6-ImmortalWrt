#!/bin/bash
#
# diy-part2.sh —— 在 make defconfig 之前执行
#
# 作用：对源码树做最后的小改动（打包日期、Rust 编译开关、AX6 分区表补丁）
#

set -e

echo "=============================================="
echo " DIY part 2: 源码微调"
echo "=============================================="

# ------------------------------------------------------------------
# 1) 产物文件名加日期后缀，例如
#    immortalwrt-qualcommax-ipq807x-20261202-redmi_ax6-squashfs-sysupgrade.bin
# ------------------------------------------------------------------
if ! grep -q '^BUILD_DATE' include/image.mk; then
	sed -i -e '/^IMG_PREFIX:=/i BUILD_DATE := $(shell date +%Y%m%d)' \
	       -e '/^IMG_PREFIX:=/ s/\($(SUBTARGET)\)/\1-$(BUILD_DATE)/' include/image.mk
fi

# ------------------------------------------------------------------
# 2) Rust 工具链：默认会去下载 CI 预编译的 LLVM（体积大、国内易断）
#    ImmortalWrt 25.12 的写法是 llvm.download-ci-llvm=true，改成 false 用本机
#    如果 .config 里没有选任何 rust 软件包，这段可以整段删除
# ------------------------------------------------------------------
if [ -f feeds/packages/lang/rust/Makefile ]; then
	sed -i 's/llvm\.download-ci-llvm=true/llvm.download-ci-llvm=false/g' feeds/packages/lang/rust/Makefile
fi

# ------------------------------------------------------------------
# 3) 【关键】AX6 分区表补丁
#
#    本机（Redmi AX6 128MB）已被第三方 U-Boot 改成「单 UBI 扩容」布局：
#        rootfs @ 0xa00000  大小 0x6640000 (102.25MB)
#    而 OpenWrt / ImmortalWrt 的 DTS 默认是：
#        pstore     @ 0x900000  1MB
#        ubi_kernel @ 0xa00000  35.75MB
#        rootfs     @ 0x2dc0000  82MB
#
#    两者偏移不同，不改正直接刷会因内核在 0x2dc0000 找不到 UBI 而起不来。
#    补丁脚本会替换 ipq8071-ax3600.dtsi 的分区节点，并删掉 ipq8071-ax6.dts
#    里的 &rootfs 覆盖（否则又会改回 82MB）。
#
#    脚本自带幂等与自检，失败会直接中断编译，避免白跑几小时。
# ------------------------------------------------------------------
PATCH_SCRIPT="$GITHUB_WORKSPACE/scripts/patch-ax6-parts.py"
if [ -f "$PATCH_SCRIPT" ]; then
	echo "--- 应用 AX6 分区表补丁 ---"
	python3 "$PATCH_SCRIPT" .
else
	echo "!!! 找不到 $PATCH_SCRIPT，分区布局将不匹配实机 U-Boot !!!"
	echo "!!! 中止编译，避免产出无法启动的固件            !!!"
	exit 1
fi

echo "DIY part 2 完成。"
