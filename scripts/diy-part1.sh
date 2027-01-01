#!/bin/bash
# Run inside the ImmortalWrt tree before feeds update.
# Third-party packages: OpenClash + OpenList2 + ddnsto + taskplan + maofan theme.
#
# Supply chain: every third-party repo is pinned to an exact commit
# (verified 2027-01-01). To update a plugin, bump its PIN_* value in a
# deliberate commit; weekly builds never silently pick up new code.
set -ex
cd package

PIN_OPENCLASH=e553e82e01c697aefbe1555261a503f425e00ccd
PIN_OPENLIST2=33b3a5d8d517984cabf6c5c4cda27062b3a04a19
PIN_DDNSTO=1e53acb0dcabb64f820022bd33ae4b002c2f783c
PIN_DDNSTO_LUCI=bea57739e0943da2441cc7afb2b5ab1ad42257eb
PIN_TASKPLAN=babd67a496a592ad9bd625fbc08db804cff45ab9
PIN_MAOFAN=81dc08a8549209b0333bfa420e911fee662fccf5

# Clone exactly one pinned commit, optionally sparse-checking out a subdir.
# $1 repo, $2 commit, $3 subdir in repo (empty = whole repo), $4 dest dir
# rm can race git background maintenance writing into .git
# ("Directory not empty"); retry a few times.
rm_rf() {
  for _ in 1 2 3 4 5; do
    rm -rf "$1" 2>/dev/null && return 0
    sleep 2
  done
  rm -rf "$1"
}

pinned_pkg() {
  git -c gc.auto=0 -c maintenance.auto=false clone --filter=blob:none --no-checkout "$1" "$4.tmp"
  if [ -n "$3" ]; then
    (cd "$4.tmp" && git sparse-checkout set "$3" && git checkout -q "$2")
    mv "$4.tmp/$3" "$4"
    rm_rf "$4.tmp"
  else
    (cd "$4.tmp" && git checkout -q "$2")
    mv "$4.tmp" "$4"
  fi
}

pinned_pkg https://github.com/vernesong/OpenClash "$PIN_OPENCLASH" luci-app-openclash luci-app-openclash
test -f luci-app-openclash/Makefile

# sbwml README: clone into package/openlist
pinned_pkg https://github.com/sbwml/luci-app-openlist2.git "$PIN_OPENLIST2" "" openlist
test -f openlist/openlist2/Makefile
test -f openlist/luci-app-openlist2/Makefile
echo "=== openlist2 Makefile (check for lite/tags options) ==="
grep -nE 'GO_PKG|TAGS|lite|PKG_VERSION' openlist/openlist2/Makefile || true

# ddnsto: linkease official source packages. The ddnsto Makefile downloads
# the official prebuilt binary per ARCH; MT7621 is ARCH=mipsel, so require
# the mipsel branch to exist or fail the build instead of shipping without it.
pinned_pkg https://github.com/linkease/nas-packages "$PIN_DDNSTO" network/services/ddnsto ddnsto
pinned_pkg https://github.com/linkease/nas-packages-luci "$PIN_DDNSTO_LUCI" luci/luci-app-ddnsto luci-app-ddnsto
test -f ddnsto/Makefile
test -f luci-app-ddnsto/Makefile
grep -q 'ifeq ($(ARCH),mipsel)' ddnsto/Makefile
grep -q 'LUCI_DEPENDS:=+ddnsto' luci-app-ddnsto/Makefile
echo "=== ddnsto Makefile (arch handling) ==="
grep -nE 'ARCH|PKG_VERSION|DDNSTO_TYPE' ddnsto/Makefile | head -20 || true

# taskplan: scheduled reboot / daily memory clean (sirpdboy)
pinned_pkg https://github.com/sirpdboy/luci-app-taskplan.git "$PIN_TASKPLAN" "" luci-app-taskplan
test -f luci-app-taskplan/luci-app-taskplan/Makefile

# MaoFan theme + app: upstream packages/* go under package/maofan/
pinned_pkg https://github.com/huladabang/luci-theme-maofan.git "$PIN_MAOFAN" "" maofan-src
mkdir -p maofan
cp -r maofan-src/packages/* maofan/
rm_rf maofan-src
test -f maofan/luci-theme-maofan/Makefile
test -f maofan/luci-app-maofan/Makefile
test -f maofan/maofan-data/Makefile
test -f maofan/maofan-stun/Makefile
