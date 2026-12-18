#!/bin/bash
# Run inside the ImmortalWrt tree before feeds update.
# Third-party packages: OpenClash + OpenList2 + ddnsto + taskplan   + maofan theme.
set -ex
cd package

sparse_pkg() {
  # $1 repo, $2 branch (empty = default branch), $3 subdir in repo, $4 dest dir
  if [ -n "$2" ]; then
    git clone --depth 1 -b "$2" --single-branch --filter=blob:none --sparse "$1" "$4.tmp"
  else
    git clone --depth 1 --single-branch --filter=blob:none --sparse "$1" "$4.tmp"
  fi
  (cd "$4.tmp" && git sparse-checkout set "$3")
  mv "$4.tmp/$3" "$4"
  rm -rf "$4.tmp"
}

sparse_pkg https://github.com/vernesong/OpenClash master luci-app-openclash luci-app-openclash

# sbwml README: clone into package/openlist
git clone --depth 1 https://github.com/sbwml/luci-app-openlist2.git openlist
test -f openlist/openlist2/Makefile
test -f openlist/luci-app-openlist2/Makefile
echo "=== openlist2 Makefile (check for lite/tags options) ==="
grep -nE 'GO_PKG|TAGS|lite|PKG_VERSION' openlist/openlist2/Makefile || true

# ddnsto: linkease official source packages. The ddnsto Makefile downloads
# the official prebuilt binary per ARCH; MT7621 is ARCH=mipsel, so require
# the mipsel branch to exist or fail the build instead of shipping without it.
sparse_pkg https://github.com/linkease/nas-packages "" network/services/ddnsto ddnsto
sparse_pkg https://github.com/linkease/nas-packages-luci "" luci/luci-app-ddnsto luci-app-ddnsto
test -f ddnsto/Makefile
test -f luci-app-ddnsto/Makefile
grep -q 'ifeq ($(ARCH),mipsel)' ddnsto/Makefile
grep -q 'LUCI_DEPENDS:=+ddnsto' luci-app-ddnsto/Makefile
echo "=== ddnsto Makefile (arch handling) ==="
grep -nE 'ARCH|PKG_VERSION|DDNSTO_TYPE' ddnsto/Makefile | head -20 || true

# taskplan: scheduled reboot / daily memory clean (sirpdboy, same source as AX3600 build)
git clone --depth 1 https://github.com/sirpdboy/luci-app-taskplan.git
test -f luci-app-taskplan/luci-app-taskplan/Makefile

# MaoFan theme + app: upstream packages/* go under package/maofan/
git clone --depth 1 https://github.com/huladabang/luci-theme-maofan.git maofan-src
mkdir -p maofan
cp -r maofan-src/packages/* maofan/
rm -rf maofan-src
test -f maofan/luci-theme-maofan/Makefile
