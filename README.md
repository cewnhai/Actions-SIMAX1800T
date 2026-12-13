# Actions-SIMAX1800T

晨讯 SIM AX18T 电信版 SIMAX1800T（MT7621、MT7905/MT7975 WiFi6 AX1800、
128MB NAND、256MB RAM、1 WAN + 3 LAN、无 USB）固件云编译，默频 + 超频双版本。

- 源码：[immortalwrt/immortalwrt](https://github.com/immortalwrt/immortalwrt) `openwrt-24.10`（内核 6.6）
- 设备：`sim_simax1800t`（ramips/mt7621）
- 主题：Argon 默认（+ argon-config）
- 插件：OpenClash（内置 mipsle-softfloat Meta 内核）、OpenList2、TTYD、ddnsto
  - 外加 zram-swap 64MB 兜底 256MB 内存，中文语言包
  - 没有 Samba / 迅雷 / OAF / EasyMesh / 猫点饭
  - 无 USB 口，OpenList2 数据放内置 NAND（`/etc/openlist2`）；
    关索引/缩略图/离线下载，别让缓存撑爆 overlay
  - ddnsto 插件已内置，账号绑定在后台「服务 → DDNSTO」里自行完成
- 默认 LAN：`192.168.2.1`，root 空密码
- WiFi 名：`1004`（2.4G/5G 同名，无密码）
- 软件流量分载默认开，LuCI 会话超时 24 小时

## 双版本区别

同一次编译出两个版本，合并在同一个 Release，文件名带后缀：

| 版本 | CPU 频率 | 说明 |
|---|---|---|
| `-880MHz` | 880MHz | 原厂默频，稳定优先 |
| `-1100MHz` | 1100MHz | 内核补丁改 CPU PLL（fbdiv 43→54，`0x362`），约 +25% 性能 |

超频补丁只在 1100MHz job 应用（`scripts/apply-oc1100.sh` 往
`target/linux/ramips/patches-6.6/` 写 `999-mt7621-oc-1100mhz.patch`）。
补丁带保护条件：只有原厂时钟设置确为晶振 40MHz、prediv 1、fbdiv 43
（即 880MHz）时才改 PLL，否则不动；改完读回，后台显示 1100MHz。
**超频未经真机验证**，且这台无 USB 风扇散热，先默频跑稳再试超频版。

## 刷机（不要刷 Breed）

这台用原厂 U-Boot，不要刷 Breed/第三方 bootloader（与 OpenWrt 不兼容）。
每版三个文件：

- `*-initramfs-factory-<频率>.bin`：原厂后台「高级 → 固件升级」上传，
  进临时系统（内存运行，不落盘）
- `*-squashfs-sysupgrade-<频率>.bin`：临时系统里确认分区后，
  在 LuCI「备份/升级」里刷入正式落盘；以后升级/切换频率也用它
- `*-initramfs-kernel-<频率>.bin`：救砖用，改名 `factory.bin` 走 TFTP

顺序（原厂状态首次刷入）：

1. 电脑网线连 LAN 口，进原厂后台（默认 192.168.2.1，账号密码看机身标签），
   「高级 → 固件升级」上传对应频率的 `initramfs-factory.bin`，等重启。
2. 临时系统地址 192.168.2.1（本固件默认 LAN），root 空密码登录 LuCI/SSH，
   先备份主要分区（至少 firmware、factory 分区）到电脑。
3. SSH 执行 `fw_printenv firmware_select`：这台是双分区设计，
   OpenWrt 只认分区 1；若输出是 `firmware_select=2`，
   执行 `fw_setenv firmware_select 1`。
4. LuCI「系统 → 备份/升级」上传同频率的 `squashfs-sysupgrade.bin`，
   不保留配置，刷完重启即正式系统。

救砖：电脑 IP 改 192.168.1.254/24，开 TFTP 服务，
把 `initramfs-kernel.bin` 改名为 `factory.bin` 放在 TFTP 目录，
路由器上电自动拉取进临时系统，再按上面第 3、4 步落盘。

## 超频风险与回滚

- 同电压硬超，发热和稳定性看芯片体质；随机重启、死机就是不稳，
  LuCI 里刷回 880MHz 版 sysupgrade（不保留配置）。
- 原厂 U-Boot 跑默频，1100MHz 版起不来时用 TFTP 救砖进临时系统，
  再刷 880MHz 版 sysupgrade。
- 验证是否真超上：后台看 CPU 频率显示 1100MHz，或 SSH 跑
  `openssl speed -evp aes-128-gcm` 对比默频（约 +25%）。

## 编译说明

- OpenList2 需要 golang ≥1.25，24.10 的 feed golang 偏旧，
  `scripts/diy-part2.sh` 按 sbwml 官方说明把
  `feeds/packages/lang/golang` 换成 `sbwml/packages_lang_golang` 的 `26.x` 分支。
- OpenClash 内核在编译时下载内置，下载失败或架构不对（非 MIPS）
  会让构建直接失败，不会出没内核的固件。
- ddnsto 来自 linkease 官方源码包（`linkease/nas-packages` 的
  `network/services/ddnsto` + `linkease/nas-packages-luci` 的
  `luci/luci-app-ddnsto`），其 Makefile 按 ARCH=mipsel 下载官方
  mipsel 二进制；diy-part1 拉取后校验 Makefile 含 mipsel 分支，
  defconfig 后 workflow 逐项核对设备与插件是否选中，没选中直接报错。
