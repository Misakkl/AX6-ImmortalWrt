#!/bin/bash
#
# diy-part2.sh —— 在 make defconfig 之前执行
#
# 作用：对源码树做最后的小改动（打包日期、Rust 编译开关等）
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
# 3) 可选：把 256M 机型的 UBI 分区再扩到 122M（默认已是单分区 230M，一般不用改）
#    如需缩小给别的分区留空间，按实际 DTS 里的 reg 改：
#    target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8071-ax6.dts
# ------------------------------------------------------------------
# sed -i 's/reg = <0x5c0000 0xe600000>;/reg = <0x5c0000 0x7a40000>;/' \
#	target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8071-ax6.dts

echo "DIY part 2 完成。"
