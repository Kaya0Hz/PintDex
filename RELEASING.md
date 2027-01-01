# Releasing PintDex

Android only installs an update signed with the same key as the installed app, so releases need one permanent signing key. Tag builds fail without it. One-time setup, outside this repo:

```bash
keytool -genkeypair -v -keystore pintdex-release.jks -alias pintdex -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=PintDex"
base64 -w0 pintdex-release.jks
```

Use a password of letters and numbers. Add two repository secrets: `RELEASE_KEYSTORE_BASE64` (the output of the second command) and `RELEASE_KEYSTORE_PASSWORD`. Never commit the key, and keep a safe backup of it and its password: if it is lost, existing installs can never be updated.

Then tag a commit and push the tag to trigger CI:

```bash
git tag -a v1.0.0 -m "v1.0.0"
git push origin v1.0.0
```

This runs the checks and tests, builds the release APK and AAB (named like `PintDex-1.0.0.apk`, plus one per processor type like `PintDex-1.0.0-arm64-v8a.apk` for F-Droid), attaches them to a GitHub Release, and publishes the Linux Docker image.
