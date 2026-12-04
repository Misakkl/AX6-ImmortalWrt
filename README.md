# ImmortalWrt for Redmi AX6

[![Build Firmware](https://github.com/Misakkl/AX6-ImmortalWrt/actions/workflows/build-firmware.yml/badge.svg)](https://github.com/Misakkl/AX6-ImmortalWrt/actions/workflows/build-firmware.yml)

为 **Redmi AX6** 定制的 ImmortalWrt 25.12 固件编译仓库，每周自动检查上游更新。

- 固件源码：官方 [immortalwrt/immortalwrt](https://github.com/immortalwrt/immortalwrt) `openwrt-25.12`
- 默认主题：[anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)
- 默认 LAN 地址：**10.10.14.1**

---

## 硬件参数

| 项目 | 参数 |
| --- | --- |
| SoC | Qualcomm IPQ8071A（4×A53 1.4GHz + 双核 NPU） |
| 内存 | 512MB |
| 闪存 | 128MB SPI-NAND |
| 无线 | QCN5054 + QCN5024（Wi-Fi 6, AX3000） |
| 网口 | 1× 1G WAN + 3× 1G LAN |
| 分区布局 | 单 UBI 扩容：`rootfs` @ 0xa00000，102.25MB |
| 编译目标 | `qualcommax / ipq807x` |

---

## 默认地址

刷完固件后：

| 用途 | 地址 |
| --- | --- |
| LuCI 管理界面 | **http://10.10.14.1** |
| SSH | `ssh root@10.10.14.1` |
| DHCP 池 | `10.10.14.100` ~ `10.10.14.249` |

出厂默认是 `192.168.1.1`，本固件用官方 Kconfig 机制改成 `10.10.14.1`：

```
CONFIG_IMAGEOPT=y
CONFIG_PREINITOPT=y
CONFIG_TARGET_DEFAULT_LAN_IP_FROM_PREINIT=y
CONFIG_TARGET_PREINIT_IP="10.10.14.1"
CONFIG_TARGET_PREINIT_BROADCAST="10.10.14.255"
```

工作方式：启用 `TARGET_DEFAULT_LAN_IP_FROM_PREINIT` 后，
`package/base-files/Makefile` 会生成 `/etc/board.d/99-lan-ip`，
首次启动时把 `10.10.14.1` 直接写进 `board.json`，`config_generate` 照着生成
`/etc/config/network`——**一生成就是对的，不是刷完再改**。

`files/etc/uci-defaults/99-set-default-lan-ip` 作为兜底：万一 board.d 机制失效，
它会在首次启动时再检查一次，且只在自己是出厂默认值时才改。

---

## 自动编译

两个触发方式：

| 触发 | 说明 |
| --- | --- |
| **定时** | 每周六 02:00（北京时间）自动检查上游，有更新才编译 |
| **手动** | Actions → Run workflow |

变更检测逻辑：解析上游分支最新 commit，与历史 Release 正文里记录的
`源码 commit` 比对，没变化就跳过，不浪费编译额度。

需要强制重编时，勾选 `force` 输入即可。

---

## 编译产物

```
immortalwrt-qualcommax-ipq807x-YYYYMMDD-redmi_ax6-squashfs-sysupgrade.bin
```

另附 `sha256sums`，刷机前建议核对。

---

## 刷机

> ⚠️ **本机型比 MTK 机型麻烦。** Redmi AX6 是 Qualcomm 平台，
> 扩容所需的 U-Boot 不由 ImmortalWrt 构建，需要自行准备。
> 全程不要断电，刷前务必备份分区。

---

### 第 0 步：解锁 SSH（原厂固件必做）

#### 0.1 降级到 1.0.16

AX6 的解锁依赖固件漏洞，**必须先降级到官方 1.0.16**：

```
https://cdn.cnbj1.fds.api.mi-img.com/xiaoqiang/rom/ra69/miwifi_ra69_firmware_a7244_1.0.16.bin
```

用小米官方修复工具刷入（关掉 Windows 防火墙，否则收不到请求）。

#### 0.2 开启 SSH（两种方法择一）

**方法 A：一键工具（较省事）**

社区有「小米/红米 AX 全系一键 SSH 工具」，支持 AX6。在 Windows 上运行
`run.bat`，选 1 填路由器 IP，选 2 开启 SSH。

> 注意：这种方式开的 SSH **不固化，重启失效**，需要第 3 步固化。

**方法 B：小米换机漏洞（传统方法，需辅助设备）**

利用「小米换机」功能，需要**一台带无线功能的 OpenWrt 设备**做辅助
（可以用 VMware 虚拟机 + 支持无线的 OpenWrt 镜像）。

原理：辅助 OpenWrt 起一个伪造的换机服务端，AX6 连上来时会下发
命令执行，从而打开 SSH。具体脚本见社区的 `wireless.sh`。

#### 0.3 登录

```bash
ssh root@192.168.31.1
```

---

### 第 1 步：备份分区（非常重要）

```bash
cat /proc/mtd              # 先看清分区表，不同版本编号可能不同
mkdir -p /tmp/bak

# 关键分区：0:appsbl(U-Boot) 和 0:art(无线校准)
dd if=/dev/mtdblock$(grep '"0:appsbl"' /proc/mtd | sed 's/mtd\([0-9]*\).*/\1/') \
   of=/tmp/bak/appsbl.bin 2>/dev/null
dd if=/dev/mtdblock$(grep '"0:art"' /proc/mtd | sed 's/mtd\([0-9]*\).*/\1/') \
   of=/tmp/bak/art.bin 2>/dev/null

sha256sum /tmp/bak/*.bin
```

**立刻下载到电脑：**

```bash
scp root@192.168.31.1:/tmp/bak/*.bin ./
```

> `0:art` 分区含无线校准数据，丢了 WiFi 就废了。

---

### 第 2 步：刷入 U-Boot

> ❗ **本仓库不提供 AX6 的 U-Boot。**
> ImmortalWrt 源码树里没有 ipq807x 的 uboot 包，扩容布局的 U-Boot
> 只能从社区获取。

#### 2.1 U-Boot 从哪来

以下是目前能找到的公开来源，**都能下载到实体文件**，但都是第三方，
请自行核对：

| 来源 | 内容 |
| --- | --- |
| [fightroad/AX6-OpenWRT](https://github.com/fightroad/AX6-OpenWRT/tree/main/ax6-uboot) | `ax6-uboot-stock.bin`、`104大分区/`、`120大分区/` 对应 mibib，附 `简单教程.txt` |
| [恩山：ax6/ax3600 不死 uboot](https://www.right.com.cn/forum/thread-8253493-1-1.html) | 原理与讨论，最早的出处 |
| [Kwrt：AX6 解锁SSH刷U-Boot与OpenWrt](https://openwrt.ai/%E7%BA%A2%E7%B1%B3ax6-%E8%A7%A3%E9%94%81ssh%E5%88%B7u-boot%E4%B8%8Eopenwrt%E6%95%99%E7%A8%8B) | 完整流程，含所需工具打包 |

#### 2.2 分区布局必须先对齐

AX6 的 U-Boot 是**连 mibib 分区表一起换**的，mibib 决定 bootloader 眼中的分区大小。
**mibib 和固件布局不一致就起不来。**

**本仓库的固件已按「单 UBI 扩容」布局打过补丁**，与常见第三方 U-Boot 一致：

| 分区 | 偏移 | 大小 |
| --- | --- | --- |
| `0:mibib` | 0x100000 | 1MB |
| `0:appsbl`（U-Boot） | 0x700000 | 1MB |
| `0:art`（无线校准） | 0x800000 | 512KB |
| **`rootfs`（UBI）** | **0xa00000** | **102.25MB** |

而 OpenWrt / ImmortalWrt 的 DTS 默认是：

```
pstore     @ 0x900000   1MB
ubi_kernel @ 0xa00000   35.75MB
rootfs     @ 0x2dc0000  82MB
```

**两者偏移不同。** 如果不打补丁直接刷，sysupgrade 会把固件写到 mtd 的
`rootfs`（0xa00000），但新固件的 DTB 声明 rootfs 在 0x2dc0000，
重启后内核去那里找 UBI 会失败——**起不来**。

补丁在 [`scripts/patch-ax6-parts.py`](scripts/patch-ax6-parts.py)，
编译时自动应用并校验（CI 里补丁没生效会直接中止，不会产出废固件）。

> 换 mibib 变体（104大分区 / 120大分区）等于换分区表，
> 换了之后本固件就对不上了，需要同步改 DTS 里的 `reg`。

### 分区核对

刷之前先确认：

```bash
cat /proc/mtd
```

应看到 `rootfs` 大小约 `06640000`（102MB）、`0:appsbl` 在 `0x700000`。
对不上说明你的机器不是这套布局，**先别刷**。

#### 2.3 刷写

> ⚠️ **写错分区直接变砖。** 动手前先备份 `0:mibib` 和 `0:appsbl`。

```bash
# 先确认分区名和编号（各版本可能不同，务必以实机为准）
cat /proc/mtd

# 备份两个要动的分区
dd if=/dev/mtdblock1 of=/tmp/bak/mibib.bin 2>/dev/null
dd if=/dev/mtdblock7 of=/tmp/bak/appsbl.bin 2>/dev/null
sha256sum /tmp/bak/*.bin
scp /tmp/bak/*.bin root@<你的电脑>:/   # 立刻下载
```

核对无误后刷入（以 mtd1=mibib、mtd7=appsbl 为例）：

```bash
scp ax6-uboot-mibib.bin ax6-uboot-stock.bin root@192.168.31.1:/tmp/
ssh root@192.168.31.1

# mibib 分区表
mtd erase /dev/mtd1
mtd write /tmp/ax6-uboot-mibib.bin /dev/mtd1
mtd verify /tmp/ax6-uboot-mibib.bin /dev/mtd1

# U-Boot 本体
mtd erase /dev/mtd7
mtd write /tmp/ax6-uboot-stock.bin /dev/mtd7
mtd verify /tmp/ax6-uboot-stock.bin /dev/mtd7
```

`mtd verify` 两个都要出现 `Success`。**两个都成功后再断电**，
不要只刷一半就重启。

### 第 3 步：进 U-Boot 恢复界面刷固件

刷好 U-Boot 后断电，然后：

1. 网线接路由器 **LAN 口**
2. 按住 **reset** 不放，再插电源
3. 等指示灯闪烁后松手（具体时序以你所用 U-Boot 的说明为准）
4. 电脑网卡设静态 IP `192.168.1.10/24`，清一次浏览器缓存
5. 浏览器打开 **http://192.168.1.1**

进 U-Boot Web 后，上传**本仓库 Release 里的**：

| 文件 | 什么时候用 |
| --- | --- |
| `*factory.ubi` | **首次刷机用这个**（从原厂/U-Boot 直接装） |
| `*squashfs-sysupgrade.bin` | 已经是 OpenWrt 时升级用 |

刷完自动重启，访问 **http://10.10.14.1**，首次登录无密码。

> 进系统后立刻 `passwd` 设 root 密码。
> 如果静态 IP 改过记得改回自动。

---

### 不想扩容的话

如果不想折腾 U-Boot，可以用 stock 布局，直接在原厂分区上刷：

1. 把 `config/256m.config` 里的设备改为
   `CONFIG_TARGET_qualcommax_ipq807x_DEVICE_redmi_ax6-stock=y`
2. 重新编译，或用 Actions 手动触发一次
3. 在 OpenWrt 系统里 `sysupgrade` 刷入

**代价**：可用空间小很多（约 36MB 系统分区 + 31MB overlay），
装不下全部插件，需要精简包清单。

---

### 关于无线性能的提醒

AX6 在开源 ath11k 驱动下的无线性能**不如原厂闭源驱动**，
这是已知情况。刷之前请确认能接受这点。

---

## 默认配置说明

- 主题：**Vantage**（含中文语言包）
- 包管理器：**apk**（ImmortalWrt 25.12 默认，非 opkg）
- Web 服务器：`uhttpd` + `uhttpd-mod-ubus`
- 无线：`wpad-openssl`
- 共 **386** 个软件包

### 核心内置

| 类别 | 包 |
| --- | --- |
| 代理分流 | `luci-app-openclash`（含 kmod-tun / kmod-nft-tproxy / kmod-inet-diag / ruby / ruby-yaml / dnsmasq-full） |
| 网络加速 | `luci-app-sqm` + `kmod-tcp-bbr` |
| 端口映射 | `luci-app-upnp` + `miniupnpd-nftables` |
| 流量统计 | `luci-app-wifihistory`、`luci-app-nlbwmon` |
| 应用过滤 | `luci-app-appfilter` + `appfilter` + `kmod-oaf` |
| 文件管理 | `luci-app-filemanager`、`luci-app-commands`、`luci-app-ttyd` |
| 运维 | `luci-app-watchcat`、`luci-app-advanced-reboot`、`zram-swap` |
| 温度监控 | `luci-app-statistics`、`collectd-mod-thermal`、`lm-sensors` |

> OpenClash 首次使用前请先看 [OpenClash 断网排查](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/blob/main/OPENCLASH-断网排查.md)，
> 默认 DNS 用的是被墙的 DoH，在国内会表现为「一开就没网」。

---

## 软件源

ImmortalWrt 25.12 使用 **apk**，源配置在：

```
/etc/apk/repositories.d/distfeeds.list     # 官方源
/etc/apk/repositories.d/customfeeds.list   # 自定义源
/etc/apk/keys/                             # 签名公钥
```

常用操作：

```sh
apk update
apk add <包名>
apk del <包名>
apk search <关键词>
```

---

## 目录结构

```
.
├── .github/workflows/
│   ├── build-firmware.yml    # 固件编译
├── config/
│   └── 256m.config           # 固件配置
├── files/                    # 自定义 overlay
│   └── etc/uci-defaults/
│       └── 99-set-default-lan-ip
├── diy-part1.sh              # feeds update 前执行
├── diy-part2.sh              # defconfig 前执行
├── feeds.conf.default
└── package/                  # 本地私有包（可选）
```

---

## 致谢

- [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) — CI 模板来源

## License

[MIT](LICENSE)
