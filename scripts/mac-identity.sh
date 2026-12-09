#!/bin/sh
# The Developer ID certificate for a release build, in a keychain made for this one run and removed after it.
#
#   scripts/mac-identity.sh import <keychain path>   # prints the identity's SHA-1, for MAC_SIGN_IDENTITY
#   scripts/mac-identity.sh remove <keychain path>
#
# `import` reads MACOS_DEVELOPER_ID_P12_B64 (the certificate and its key, a .p12, base64) and
# MACOS_DEVELOPER_ID_P12_PASSWORD from the environment. The keychain gets a random password nobody keeps, lets
# codesign use the key without asking, and is put in the search list, where codesign looks for the certificate's
# chain. macOS only (security).
set -eu
action=$1
keychain=$2

case "$action" in
  import)
    : "${MACOS_DEVELOPER_ID_P12_B64:?the certificate, a .p12 in base64}"
    : "${MACOS_DEVELOPER_ID_P12_PASSWORD:?the password the .p12 was exported with}"
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    password=$(/usr/bin/openssl rand -hex 24)
    printf '%s' "$MACOS_DEVELOPER_ID_P12_B64" | /usr/bin/base64 -D > "$work/developer-id.p12"
    security create-keychain -p "$password" "$keychain" >&2
    # No lock on sleep or after a while: a notarization may wait many minutes between two signatures.
    security set-keychain-settings "$keychain" >&2
    security unlock-keychain -p "$password" "$keychain" >&2
    security import "$work/developer-id.p12" -k "$keychain" -f pkcs12 -P "$MACOS_DEVELOPER_ID_P12_PASSWORD" -T /usr/bin/codesign >&2
    security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" > /dev/null
    # Beside the keychains already searched, not in place of them.
    # shellcheck disable=SC2046
    security list-keychains -d user -s "$keychain" $(security list-keychains -d user | sed 's/^ *"//; s/"$//') >&2
    found=$(security find-identity -v -p codesigning "$keychain" | grep 'Developer ID Application: ' || true)
    [ "$(printf '%s\n' "$found" | grep -c .)" = 1 ] || {
      echo "the .p12 must hold exactly one valid Developer ID Application identity; found:" >&2
      security find-identity -p codesigning "$keychain" >&2
      exit 1
    }
    printf '%s\n' "$found" | awk '{print $2}'
    ;;
  remove)
    security delete-keychain "$keychain" 2>/dev/null || true
    ;;
  *)
    echo "import or remove, not: $action" >&2
    exit 1
    ;;
esac
