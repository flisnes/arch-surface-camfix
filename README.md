# Surface Pro 4 camera fix (dw9719 VCM)

Makes the **front (ov5693)** and **rear (ov8865)** cameras work on a Surface Pro 4
running Arch + the `linux-surface` kernel, where they otherwise fail to appear in
libcamera (`cam --list` shows nothing).

## The problem

A kernel regression. The `dw9719` autofocus voice-coil-motor (VCM) driver had its
`i2c_device_id` match table removed (it now matches only OpenFirmware/`compatible`
strings). But the `ov8865` sensor driver instantiates the VCM as a plain i2c device
named `dw9719` (modalias `i2c:dw9719`) with **no `compatible`** — so nothing matches
and the VCM driver never binds.

Because v4l2-async sub-device notifiers are **hierarchical**, that single unbindable
autofocus chip keeps `ov8865`'s lens sub-notifier open, which keeps `ipu3-cio2`'s
parent notifier from ever completing. `cio2_notifier_complete()` therefore never runs,
so the **sensor → CSI-2 media links are never created for *either* camera**, and
libcamera enumerates zero cameras.

Diagnosis confirmation (on a broken system):

```
cat /sys/kernel/debug/v4l2-async/pending_async_subdevices
# ov8865 3-0010:
#   [fwnode] dev=i2c-INT347A:00-VCM, node=dw9719-0   <-- stuck waiting on the VCM
```

## The fix

`dw9719.c` here is the in-tree driver with the `i2c_device_id` table restored:

```c
static const struct i2c_device_id dw9719_id_table[] = {
        { "dw9719", DW9719 },
        { }
};
MODULE_DEVICE_TABLE(i2c, dw9719_id_table);
/* ... and  .id_table = dw9719_id_table  in the i2c_driver struct */
```

It is packaged as a **DKMS** module so it installs into `/lib/modules/<k>/updates/dkms/`
(overriding the broken in-tree module) and **auto-rebuilds on every kernel update**.

## Install (e.g. after a reinstall)

```bash
# Kernel headers for the kernel you boot must be present, e.g.:
sudo pacman -S linux-surface-headers     # or linux-headers for the stock kernel

sudo ./install.sh
```

Then `cam --list` should show:

```
1: Internal back camera  (\_SB_.PCI0.I2C3.CAMR)
2: Internal front camera (\_SB_.PCI0.I2C2.CAMF)
```

Quick live preview: `qcam`. App access (browsers, GNOME Snapshot): install
`pipewire-libcamera` and restart PipeWire / re-login.

## Uninstall

```bash
sudo ./uninstall.sh
```

## Notes / limitations

- **Color is uncalibrated.** No Surface-specific `ov5693.yaml` / `ov8865.yaml` IPA
  tuning files exist, so libcamera falls back to `uncalibrated.yaml`; images are real
  but white balance/color will look off (often greenish).
- The IR camera (`ov7251`) connects but isn't used.
- If you boot a kernel whose `-headers` package isn't installed, DKMS can't build for
  it — install the matching headers and run `sudo dkms autoinstall`.
- Verified on kernel `6.19.8-arch1-3-surface`. The same regression is present in the
  stock `linux 7.0.x` kernel, so this fix applies there too.

## What's here

| File | Purpose |
|------|---------|
| `dw9719.c` | Patched driver (i2c_device_id restored) |
| `Makefile` | `obj-m += dw9719.o` |
| `dkms.conf` | DKMS packaging (installs to `updates/`, autoinstall on kernel upgrade) |
| `install.sh` | One-shot installer (deps + DKMS add/build/install + load) |
| `uninstall.sh` | Remove the DKMS module |
