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
| 分区布局 | OpenWrt expand layout（UBI 扩容） |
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
> 需要从社区获取（恩山论坛、相关 GitHub 仓库等）。

拿到 U-Boot 后，写入 `0:appsbl` 分区：

```bash
scp uboot-*.bin root@192.168.31.1:/tmp/
ssh root@192.168.31.1

# 确认目标分区
cat /proc/mtd | grep appsbl

# 写入（把 mtdX 换成上面查到的编号）
mtd write /tmp/uboot-*.bin /dev/mtdX
```

> ⚠️ 写错分区会直接变砖。**写入前先 `dd` 备份 `0:appsbl`**，
> 万一刷坏还能从 U-Boot 恢复模式写回。

---

### 第 3 步：进 U-Boot 恢复界面刷固件

刷好 U-Boot 后：

1. 断电，网线接 **LAN 口**
2. 按住 reset 上电（具体按键/指示灯时序以你所用 U-Boot 的说明为准）
3. 电脑设静态 IP（通常 `192.168.1.2/24`）
4. 浏览器打开 U-Boot 的 Web 界面
5. 上传本仓库的 `*squashfs-sysupgrade.bin`

完成后访问 **http://10.10.14.1**。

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
