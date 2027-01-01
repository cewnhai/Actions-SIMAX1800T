#!/bin/bash
# Run inside the ImmortalWrt tree after feeds install, before make defconfig.
set -ex

# Default LAN 192.168.2.1
sed -i 's/192.168.1.1/192.168.2.1/g' package/base-files/files/bin/config_generate
grep -q '192.168.2.1' package/base-files/files/bin/config_generate

# Root with empty password on first boot
sed -i 's/^root:[^:]*:/root::/' package/base-files/files/etc/shadow
grep -q '^root::' package/base-files/files/etc/shadow

# OpenList2 needs golang >= 1.25. ImmortalWrt 25.12 feed golang defaults
# to 1.26, so the 24.10-era sbwml golang replacement hack is gone.
# Just log the feed version; if upstream ever drops below 1.25 the
# OpenList2 build will fail loudly instead of shipping broken.
echo "=== golang feed version ==="
grep -E '^GO_DEFAULT_VERSION' feeds/packages/lang/golang/golang-values.mk || true

# Built-in OpenClash Meta core (mipsle-softfloat for MT7621/mipsel_24kc),
# so it works without a first download and does not eat overlay space.
# Supply chain: the tarball is pinned by SHA256 (verified 2027-01-01);
# if upstream publishes a new core the build fails here until the pin is
# deliberately bumped.
CORE_SHA256=f11153ad57f8a5a43a7cd5b359e9d6efd2867b5ed0a7c821625779fb67978246
mkdir -p files/etc/openclash/core
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 -o "$tmp/core.tar.gz" \
  https://raw.githubusercontent.com/vernesong/OpenClash/core/master/meta/clash-linux-mipsle-softfloat.tar.gz
echo "$CORE_SHA256  $tmp/core.tar.gz" | sha256sum -c -
tar -xzf "$tmp/core.tar.gz" -C "$tmp" clash
test -f "$tmp/clash"
cp "$tmp/clash" files/etc/openclash/core/clash_meta
chmod +x files/etc/openclash/core/clash_meta
# Fail the build if the downloaded core is not a MIPS binary
file files/etc/openclash/core/clash_meta | tee /dev/stderr | grep -qi 'MIPS'

# Also produce a raw factory image (kernel padded to KERNEL_SIZE + UBI)
# that the stock U-Boot can write directly to the firmware partition.
# Upstream only ships sysupgrade-tar + initramfs for this board; the
# recipe matches hiwifi_hc5962 / jcg_q20 (same NAND layout style).
python3 - <<'PYEOF'
import pathlib
p = pathlib.Path("target/linux/ramips/image/mt7621.mk")
s = p.read_text()
old = """define Device/sim_simax1800t
  $(Device/haier-sim_wr1800k)
  DEVICE_VENDOR := SIM
  DEVICE_MODEL := SIMAX1800T
endef"""
new = """define Device/sim_simax1800t
  $(Device/haier-sim_wr1800k)
  DEVICE_VENDOR := SIM
  DEVICE_MODEL := SIMAX1800T
  IMAGES += factory.bin
  IMAGE/factory.bin := append-kernel | pad-to $$(KERNEL_SIZE) | append-ubi | check-size
endef"""
assert s.count(old) == 1, "sim_simax1800t device block not found exactly once"
p.write_text(s.replace(old, new))
print("factory image added to sim_simax1800t")
PYEOF
grep -A6 'define Device/sim_simax1800t' target/linux/ramips/image/mt7621.mk
