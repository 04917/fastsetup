#!/usr/bin/env bash
#
# Copyright (C) 2026 04917
# SPDX-License-Identifier: Apache-2.0
#
# Fast setup script for Samsung Galaxy A32 4G (a32 / mt6768-common) on Starlight Android 17.
# Clones device trees, vendor trees, kernel source, hardware HALs, IMS stack, and optional Dolby.
#
# Quick usage (run from your ROM root directory):
#   curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- --variant dolbyssdax3
#   curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- --variant dolbydms

set -euo pipefail

VARIANT="${VARIANT:-base}"
ROOT_DIR="${ROOT_DIR:-$PWD}"
DEPTH="${DEPTH:-1}"
JOBS="${JOBS:-4}"
USE_SSH="${USE_SSH:-0}"
MINIMAL="${MINIMAL:-0}"
FORCE="${FORCE:-0}"
DRY_RUN="${DRY_RUN:-0}"
MANIFEST_ONLY="${MANIFEST_ONLY:-0}"
GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

if [[ -t 1 ]]; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_GREEN=$'\033[0;32m'
    C_YELLOW=$'\033[0;33m'
    C_RED=$'\033[0;31m'
    C_CYAN=$'\033[0;36m'
else
    C_RESET="" C_BOLD="" C_GREEN="" C_YELLOW="" C_RED="" C_CYAN=""
fi

log_info()  { printf '%s[INFO]%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }
log_ok()    { printf '%s[ OK ]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
log_warn()  { printf '%s[WARN]%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
log_err()   { printf '%s[ERR ]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

usage() {
    cat <<'EOF'
Usage: setup.sh [OPTIONS]

Options:
  -v, --variant <name>   Build variant:
                           base | starlight-17-ex                (default: no Dolby)
                           dolbyssdax3 | starlight-17-ex-dolbyssdax3  (Stock Samsung DAX3 + BakeliteDolby)
                           dolbydms | starlight-17-ex-dolbydms        (64-bit DMS SW-DAP + BakeliteDolby)
  -d, --dir <path>       ROM root directory (default: current directory)
  -j, --jobs <n>         Parallel clone jobs (default: 4)
      --minimal          Clone only device trees, vendor trees, and kernel source
      --full             Clone full git history (disable --depth=1)
      --ssh              Use git@github.com SSH URLs instead of HTTPS
      --force            Hard-reset existing matching repos to origin/<branch>
      --manifest-only    Download a32.xml into .repo/local_manifests/ instead of cloning
      --dry-run          Print planned clone actions without modifying anything
  -h, --help             Show this help message

Environment variables:
  VARIANT, ROOT_DIR, DEPTH, JOBS, USE_SSH, MINIMAL, FORCE, DRY_RUN, GH_TOKEN / GITHUB_TOKEN
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--variant)
            VARIANT="${2:?missing argument for --variant}"
            shift 2
            ;;
        -d|--dir)
            ROOT_DIR="${2:?missing argument for --dir}"
            shift 2
            ;;
        -j|--jobs)
            JOBS="${2:?missing argument for --jobs}"
            shift 2
            ;;
        --minimal)
            MINIMAL=1
            shift
            ;;
        --full)
            DEPTH=0
            shift
            ;;
        --ssh)
            USE_SSH=1
            shift
            ;;
        --force)
            FORCE=1
            shift
            ;;
        --manifest-only)
            MANIFEST_ONLY=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            log_err "Unknown option: $1"
            usage >&2
            exit 2
            ;;
    esac
done

case "$VARIANT" in
    base|starlight-17-ex)
        MANIFEST_BRANCH="starlight-17-ex"
        COMMON_BRANCH="starlight-17-ex"
        VENDOR_BRANCH="starlight-17-ex"
        DOLBY_MODE="none"
        ;;
    dolbyssdax3|ssdax3|dax3|starlight-17-ex-dolbyssdax3)
        MANIFEST_BRANCH="starlight-17-ex-dolbyssdax3"
        COMMON_BRANCH="starlight-17-ex-dolbyssdax3"
        VENDOR_BRANCH="starlight-17-ex"
        DOLBY_MODE="ssdax3"
        ;;
    dolbydms|dms|starlight-17-ex-dolbydms)
        MANIFEST_BRANCH="starlight-17-ex-dolbydms"
        COMMON_BRANCH="starlight-17-ex-dolbydms"
        VENDOR_BRANCH="starlight-17-ex-dolbydms"
        DOLBY_MODE="dms"
        ;;
    *)
        log_err "Invalid variant: '$VARIANT' (expected: base, dolbyssdax3, or dolbydms)"
        exit 2
        ;;
esac

command -v git >/dev/null 2>&1 || { log_err "git is required"; exit 1; }

if [[ "$MANIFEST_ONLY" == "1" ]]; then
    command -v curl >/dev/null 2>&1 || { log_err "curl is required for --manifest-only"; exit 1; }
    DEST="$ROOT_DIR/.repo/local_manifests/a32.xml"
    URL="https://raw.githubusercontent.com/04917/local_manifests/${MANIFEST_BRANCH}/a32.xml"
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[dry-run] Would download $URL -> $DEST"
        exit 0
    fi
    mkdir -p "$(dirname "$DEST")"
    curl -fsSL "$URL" -o "$DEST"
    log_ok "Saved local manifest ($MANIFEST_BRANCH) -> $DEST"
    log_info "Run: repo sync -c --no-clone-bundle --optimized-fetch --prune -j\$(nproc)"
    exit 0
fi

# Build repository list: "path|owner/repo|branch|replace_if_different"
REPOS=(
    # Device trees
    "device/samsung/a32|04917/android_device_samsung_a32|starlight-17-ex|1"
    "device/samsung/mt6768-common|04917/android_device_samsung_mt6768-common|${COMMON_BRANCH}|1"
    # Vendor trees
    "vendor/samsung/a32|04917/android_vendor_samsung_a32|${VENDOR_BRANCH}|1"
    "vendor/samsung/mt6768-common|04917/android_vendor_samsung_mt6768-common|${VENDOR_BRANCH}|1"
    # Kernel source
    "kernel/samsung/mt6768|04917/android_kernel_samsung_mt6768|starlight-17-ex|1"
)

if [[ "$MINIMAL" != "1" ]]; then
    REPOS+=(
        # Hardware & MediaTek SEPolicy
        "device/mediatek/sepolicy_vndr|LineageOS/android_device_mediatek_sepolicy_vndr|lineage-24.0|1"
        "hardware/mediatek|04917/hardware_mediatek|lineage-24.0|1"
        "hardware/samsung|LineageOS/android_hardware_samsung|lineage-24.0|1"
        "hardware/samsung_slsi/nfc|LineageOS/android_hardware_samsung_slsi_nfc|lineage-24.0|1"
        # IMS (krazey ImsStack + ImsMedia + CarrierSettings)
        "packages/modules/ImsStack|krazey/ImsStack|main|1"
        "packages/modules/ImsMedia|krazey/ImsMedia|main|1"
        "packages/apps/CarrierSettings|krazey/CarrierSettings|main|1"
    )

    # Nested repos cloned strictly AFTER their parent directories finish cloning
    POST_REPOS=(
        "hardware/samsung/nfc|LineageOS/android_hardware_samsung_nfc|lineage-23.2|1"
    )

    if [[ "$DOLBY_MODE" == "ssdax3" ]]; then
        REPOS+=(
            "packages/apps/BakeliteDolby|04917/packages_apps_BakeliteDolby|main|1"
        )
    elif [[ "$DOLBY_MODE" == "dms" ]]; then
        REPOS+=(
            "hardware/dolby|04917/hardware_dolby|17|1"
            "packages/apps/BakeliteDolby|04917/packages_apps_BakeliteDolby|main|1"
        )
    fi
else
    POST_REPOS=()
fi

# Configure git auth helper for private repos (e.g. packages_apps_BakeliteDolby)
GIT_AUTH_ARGS=()
if [[ "$USE_SSH" != "1" ]]; then
    if [[ -n "$GH_TOKEN" ]]; then
        GIT_AUTH_ARGS+=(-c "http.https://github.com/.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')")
    elif command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        GIT_AUTH_ARGS+=(-c "credential.https://github.com.helper=" -c "credential.https://github.com.helper=!/usr/bin/env gh auth git-credential")
    fi
fi

repo_url() {
    local slug="$1"
    if [[ "$USE_SSH" == "1" ]]; then
        printf 'git@github.com:%s.git' "$slug"
    else
        printf 'https://github.com/%s.git' "$slug"
    fi
}

normalize_slug() {
    local url="$1"
    url="${url%.git}"
    url="${url#https://github.com/}"
    url="${url#http://github.com/}"
    url="${url#git@github.com:}"
    url="${url#ssh://git@github.com/}"
    printf '%s' "$url"
}

sync_repo() {
    local rel_path="$1"
    local slug="$2"
    local branch="$3"
    local replace_diff="$4"
    local target="$ROOT_DIR/$rel_path"
    local url
    url="$(repo_url "$slug")"

    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[dry-run] $rel_path <- $slug ($branch)"
        return 0
    fi

    if [[ -e "$target/.git" ]]; then
        local cur_url cur_slug
        cur_url="$(git -C "$target" remote get-url origin 2>/dev/null || true)"
        cur_slug="$(normalize_slug "$cur_url")"

        if [[ "${cur_slug,,}" == "${slug,,}" ]]; then
            log_info "Updating $rel_path ($branch)..."
            local fetch_args=(fetch origin "$branch")
            [[ "$DEPTH" != "0" ]] && fetch_args=(fetch --depth="$DEPTH" origin "$branch")
            git "${GIT_AUTH_ARGS[@]}" -C "$target" "${fetch_args[@]}" --quiet
            if [[ "$FORCE" == "1" ]]; then
                git -C "$target" checkout -B "$branch" FETCH_HEAD --quiet
            else
                git -C "$target" checkout -B "$branch" --quiet
                git -C "$target" merge --ff-only FETCH_HEAD --quiet 2>/dev/null \
                    || git -C "$target" reset --hard FETCH_HEAD --quiet
            fi
            log_ok "Updated $rel_path ($slug @ $branch)"
            return 0
        elif [[ "$replace_diff" == "1" ]]; then
            log_warn "Replacing $rel_path (was: ${cur_slug:-non-matching}) -> $slug ($branch)"
            rm -rf "$target"
        else
            log_warn "Skipping $rel_path (different repo: $cur_slug)"
            return 0
        fi
    elif [[ -e "$target" ]]; then
        log_warn "Replacing non-git directory $rel_path -> $slug ($branch)"
        rm -rf "$target"
    fi

    mkdir -p "$(dirname "$target")"
    local clone_args=(clone --branch "$branch" --single-branch)
    [[ "$DEPTH" != "0" ]] && clone_args+=(--depth="$DEPTH")

    log_info "Cloning $slug ($branch) -> $rel_path..."
    if git "${GIT_AUTH_ARGS[@]}" "${clone_args[@]}" "$url" "$target" --quiet; then
        log_ok "Cloned $rel_path ($slug @ $branch)"
    else
        log_err "Failed cloning $slug ($branch) -> $rel_path"
        return 1
    fi
}

TOTAL_REPOS=$(( ${#REPOS[@]} + ${#POST_REPOS[@]} ))

printf '%s==> Starlight A32 4G Fast Setup%s\n' "$C_BOLD" "$C_RESET"
log_info "Root:    $ROOT_DIR"
log_info "Variant: $MANIFEST_BRANCH (minimal=$MINIMAL, depth=$DEPTH, jobs=$JOBS, ssh=$USE_SSH)"
log_info "Repos:   $TOTAL_REPOS"

mkdir -p "$ROOT_DIR"

# Always remove existing hardware/samsung (and hardware/samsung_slsi/nfc) before cloning
# fresh LineageOS hardware/samsung + full NFC stacks to avoid stale ROM/AOSP remnants.
if [[ "$MINIMAL" != "1" ]]; then
    for clean_path in "hardware/samsung" "hardware/samsung_slsi/nfc"; do
        if [[ "$DRY_RUN" == "1" ]]; then
            log_info "[dry-run] Would remove $clean_path before fresh clone"
        elif [[ -e "$ROOT_DIR/$clean_path" ]]; then
            log_warn "Removing existing $clean_path before fresh clone..."
            rm -rf "$ROOT_DIR/$clean_path"
        fi
    done
fi

TMP_STATUS_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_STATUS_DIR"' EXIT

active_jobs=0
idx=0
for entry in "${REPOS[@]}"; do
    IFS='|' read -r rel_path slug branch replace_diff <<< "$entry"
    idx=$((idx + 1))

    if [[ "$JOBS" -le 1 || "$DRY_RUN" == "1" ]]; then
        if ! sync_repo "$rel_path" "$slug" "$branch" "$replace_diff"; then
            printf '%s|%s\n' "$rel_path" "$slug" >> "$TMP_STATUS_DIR/failed"
        fi
    else
        (
            if ! sync_repo "$rel_path" "$slug" "$branch" "$replace_diff"; then
                printf '%s|%s\n' "$rel_path" "$slug" > "$TMP_STATUS_DIR/fail_$idx"
            fi
        ) &
        active_jobs=$((active_jobs + 1))
        if [[ "$active_jobs" -ge "$JOBS" ]]; then
            wait -n || true
            active_jobs=$((active_jobs - 1))
        fi
    fi
done
wait || true

# Clone nested child repos (e.g. hardware/samsung/nfc) after parent directories complete
for entry in "${POST_REPOS[@]}"; do
    IFS='|' read -r rel_path slug branch replace_diff <<< "$entry"
    if ! sync_repo "$rel_path" "$slug" "$branch" "$replace_diff"; then
        printf '%s|%s\n' "$rel_path" "$slug" >> "$TMP_STATUS_DIR/failed"
    fi
done

FAILED_LIST=()
for f in "$TMP_STATUS_DIR"/fail_* "$TMP_STATUS_DIR"/failed; do
    [[ -f "$f" ]] || continue
    while IFS= read -r line; do
        [[ -n "$line" ]] && FAILED_LIST+=("$line")
    done < "$f"
done

echo ""
if [[ "${#FAILED_LIST[@]}" -gt 0 ]]; then
    log_err "Finished with ${#FAILED_LIST[@]} failed repo(s):"
    for item in "${FAILED_LIST[@]}"; do
        IFS='|' read -r p s <<< "$item"
        log_err "  - $p ($s)"
    done
    log_warn "If a repo is private (e.g. 04917/packages_apps_BakeliteDolby), authenticate via:"
    log_warn "  GH_TOKEN=<token> curl -fsSL https://raw.githubusercontent.com/04917/fastsetup/main/setup.sh | bash -s -- -v $VARIANT"
    log_warn "  or run 'gh auth login' / pass '--ssh'"
    exit 1
fi

log_ok "All $TOTAL_REPOS repositories are ready in $ROOT_DIR ($MANIFEST_BRANCH)!"
if [[ "$DRY_RUN" != "1" ]]; then
    log_info "Next steps: source build/envsetup.sh && lunch a32-bp4a-userdebug (or your Starlight lunch target)"
fi
