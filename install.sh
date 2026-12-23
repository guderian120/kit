#!/usr/bin/env bash
set -e

VERSION="v1.0.0"
INSTALL_DIR="/usr/local/share/kit"
BIN_PATH="/usr/local/bin/kit"
TMP_DIR=$(mktemp -d)

cleanup() {
    rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

echo "Downloading guderian120/kit (${VERSION})..."
URL="https://github.com"
URL="${URL}/guderian120/kit/archive/refs/tags/${VERSION}.tar.gz"
curl -fsSL "${URL}" -o "${TMP_DIR}/kit.tar.gz"

echo "Extracting files..."
tar -xzf "${TMP_DIR}/kit.tar.gz" -C "${TMP_DIR}"

EXTRACTED_DIR="${TMP_DIR}/kit-${VERSION#v}"

echo "Installing to ${INSTALL_DIR}..."
sudo rm -rf "${INSTALL_DIR}"
sudo mkdir -p "${INSTALL_DIR}"
sudo cp -R "${EXTRACTED_DIR}/." "${INSTALL_DIR}/"

sudo chmod +x "${INSTALL_DIR}/kit"
sudo ln -sf "${INSTALL_DIR}/kit" "${BIN_PATH}"

echo "kit ${VERSION} installed! Run 'kit test' to verify."
