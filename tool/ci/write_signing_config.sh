#!/usr/bin/env bash
# Writes android/key.properties and the keystore from CI secrets, so release
# builds are signed with the permanent key.
#
# Android only installs an update signed with the same key as the installed
# app, so a release must never go out with a throwaway key: a tag build fails
# without the secrets. Other builds fall back to debug signing.
#
# Reads: RELEASE_KEYSTORE_BASE64, RELEASE_KEYSTORE_PASSWORD, GITHUB_REF
set -euo pipefail

if [ -z "${RELEASE_KEYSTORE_BASE64:-}" ] || [ -z "${RELEASE_KEYSTORE_PASSWORD:-}" ]; then
  case "${GITHUB_REF:-}" in
    refs/tags/v*)
      echo "::error::RELEASE_KEYSTORE_BASE64 and RELEASE_KEYSTORE_PASSWORD must be set to build a release."
      exit 1
      ;;
  esac
  echo "No release key: this build uses debug signing."
  exit 0
fi

umask 077
echo "$RELEASE_KEYSTORE_BASE64" | base64 -d > android/release.jks
{
  echo "storeFile=release.jks"
  echo "storePassword=$RELEASE_KEYSTORE_PASSWORD"
  echo "keyAlias=pintdex"
  echo "keyPassword=$RELEASE_KEYSTORE_PASSWORD"
} > android/key.properties
echo "Release signing is set up."
