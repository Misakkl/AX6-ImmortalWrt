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

### ⚠️ 重要：本仓库只产固件，不含 U-Boot

Redmi AX6 是 Qualcomm IPQ8071 平台，其扩容布局所需的 U-Boot
**不由 ImmortalWrt 构建**（源码树里没有 ipq807x 的 uboot 包）。
你需要自行获取社区版 U-Boot 并刷入。

### 刷机流程

1. **解锁 SSH**：小米/红米原厂固件需先开启 SSH
2. **刷入社区 U-Boot** 到 `APPSBL` 分区（具体步骤见所用 U-Boot 的说明）
3. 进 U-Boot Web 或恢复模式，刷入本仓库的
   `*squashfs-sysupgrade.bin`
4. 刷完进 **http://10.10.14.1**

### 不扩容的话

如果不想折腾 U-Boot，也可以直接用 stock 布局：
把 `config/256m.config` 里的设备改成 `xiaomi_redmi-ax6-stock` 后重新编译，
但可用空间会小很多，装不下太多插件。

> ⚠️ 刷机前务必备份原厂分区（尤其 `Factory`/ART 分区，含无线校准数据）。
> 刷 U-Boot 有变砖风险，建议备好 USB-TTL 串口线。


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
