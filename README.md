# fastsetup — Samsung Galaxy A32 4G (`a32` / `mt6768-common`)

One-line `curl` setup script to clone all required repositories (device trees, vendor trees, kernel source, clean `hardware/samsung` + full NFC (`hardware/samsung/nfc` & `hardware/samsung_slsi/nfc`), MediaTek HALs, `krazey` IMS stack, and optional Dolby Atmos) directly into your Android 17 (**Starlight**) ROM root directory.

## Quick Start

Run from your ROM root directory:

### 1. Base (`starlight-17-ex`) — Device, Vendor, Kernel, HALs, IMS
```bash
curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash
```

### 2. Dolby Stock Samsung DAX3 + BakeliteDolby (`starlight-17-ex-dolbyssdax3`)
```bash
curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- --variant dolbyssdax3
```

### 3. Dolby 64-bit SW-DAP DMS + BakeliteDolby (`starlight-17-ex-dolbydms`)
```bash
curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- --variant dolbydms
```

### 4. Minimal (ONLY device trees, vendor trees, and kernel source)
```bash
curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- --minimal
```

---

## Options

| Flag | Env var | Description |
| --- | --- | --- |
| `-v, --variant <name>` | `VARIANT` | `base` (default), `dolbyssdax3`, or `dolbydms` |
| `-d, --dir <path>` | `ROOT_DIR` | Target ROM root directory (default: `$PWD`) |
| `-j, --jobs <n>` | `JOBS` | Parallel clone workers (default: `4`) |
| `--minimal` | `MINIMAL=1` | Clone only device trees, vendor trees, and kernel source |
| `--full` | `DEPTH=0` | Clone full git history instead of `--depth=1` |
| `--ssh` | `USE_SSH=1` | Clone over SSH (`git@github.com:...`) |
| `--force` | `FORCE=1` | Hard-reset existing matching repos to `origin/<branch>` |
| `--manifest-only` | `MANIFEST_ONLY=1` | Save `a32.xml` to `.repo/local_manifests/` instead of cloning |
| `--dry-run` | `DRY_RUN=1` | Preview actions without modifying files |

### Private Repositories (Dolby variants)
`04917/packages_apps_BakeliteDolby` is private. The script automatically uses:
1. `GH_TOKEN` / `GITHUB_TOKEN` if exported,
2. `gh auth git-credential` if GitHub CLI is logged in, or
3. SSH when `--ssh` is passed.

Example with token:
```bash
GH_TOKEN=ghp_xxx curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- -v dolbydms
```
