#!/usr/bin/env bash
set -e

REPO="guderian120/kit"
VERSION="v1.0.0"
INSTALL_DIR="/usr/local/share/kit"
BIN_PATH="/usr/local/bin/kit"
TMP_DIR=$(mktemp -d)

cleanup() {
    rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

echo "Downloading ${REPO} (${VERSION})..."
curl -fsSL "https://github.com{REPO}/archive/refs/tags/${VERSION}.tar.gz" -o "${TMP_DIR}/kit.tar.gz"

echo "Extracting files..."
tar -xzf "${TMP_DIR}/kit.tar.gz" -C "${TMP_DIR}"

# GitHub archives extract to <repo>-<version_without_v> (e.g., kit-1.0.0)
EXTRACTED_DIR="${TMP_DIR}/kit-${VERSION#v}"

echo "Installing to ${INSTALL_DIR}..."
sudo rm -rf "${INSTALL_DIR}"
sudo mkdir -p "${INSTALL_DIR}"
sudo cp -R "${EXTRACTED_DIR}/." "${INSTALL_DIR}/"

sudo chmod +x "${INSTALL_DIR}/kit"
sudo ln -sf "${INSTALL_DIR}/kit" "${BIN_PATH}"

echo "kit ${VERSION} installed! Run 'kit test' to verify."
