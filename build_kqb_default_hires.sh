#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${ROOT_DIR}/.build/kqb-actions-hires"
CONFIG_REPO_DIR="${ROOT_DIR}/.build/keyboard-quantizer-b-config"
OUT_ZIP="${ROOT_DIR}/keyboard_quantizer_kqb_default_hires.zip"
JOBS="${JOBS:-4}"
VIAL_QMK_REPO="${VIAL_QMK_REPO:-https://github.com/sekigon-gonnoc/vial-qmk.git}"
VIAL_QMK_REF="${VIAL_QMK_REF:-keyboard-quantizer-b}"
CONFIG_REPO="${CONFIG_REPO:-https://github.com/hadayan0/keyboard-quantizer-b-config.git}"
CONFIG_REF="${CONFIG_REF:-85c01740dac972966bccb3db1a8160918072b578}"

if [[ ! -d "${WORK_DIR}" ]]; then
    git clone --depth=1 --branch "${VIAL_QMK_REF}" "${VIAL_QMK_REPO}" "${WORK_DIR}"
fi

if [[ ! -d "${CONFIG_REPO_DIR}" ]]; then
    git clone "${CONFIG_REPO}" "${CONFIG_REPO_DIR}"
fi

git -C "${CONFIG_REPO_DIR}" fetch --depth=1 origin "${CONFIG_REF}"
git -C "${CONFIG_REPO_DIR}" checkout --force "${CONFIG_REF}"

rm -rf "${WORK_DIR}/keyboards"
cp -r "${CONFIG_REPO_DIR}/qmk_firmware/keyboards" "${WORK_DIR}/"

CONFIG_H="${WORK_DIR}/keyboards/keyboard_quantizer/kqb/config.h"
if ! grep -q '^#define WHEEL_EXTENDED_REPORT$' "${CONFIG_H}"; then
    python3 - "${CONFIG_H}" <<'PY'
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
needle = "#define ENCODERS_PAD_B { NO_PIN }\n"
insert = (
    "\n"
    "// Forward extended wheel values from connected pointing devices, and expose\n"
    "// a high-resolution wheel descriptor to the host PC as well.\n"
    "#define WHEEL_EXTENDED_REPORT\n"
    "#define POINTING_DEVICE_HIRES_SCROLL_ENABLE\n"
)
if needle not in text:
    raise SystemExit(f"Could not find insertion point in {path}")
path.write_text(text.replace(needle, needle + insert, 1))
PY
fi

if ! grep -q '^#define WHEEL_EXTENDED_REPORT$' "${CONFIG_H}"; then
    echo "Missing WHEEL_EXTENDED_REPORT in ${CONFIG_H}" >&2
    exit 1
fi
if ! grep -q '^#define POINTING_DEVICE_HIRES_SCROLL_ENABLE$' "${CONFIG_H}"; then
    echo "Missing POINTING_DEVICE_HIRES_SCROLL_ENABLE in ${CONFIG_H}" >&2
    exit 1
fi

cd "${WORK_DIR}"

export PATH="${HOME}/.local/bin:${PATH}"

qmk setup -y
make keyboard_quantizer/kqb:default:zip -j"${JOBS}"

cp .build/keyboard_quantizer_kqb_default.zip "${OUT_ZIP}"

echo "Wrote ${OUT_ZIP}"
sha256sum "${OUT_ZIP}"
