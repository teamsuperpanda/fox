# Android release signing

Release builds fail unless the upload keystore is configured. There is no
debug-key fallback: an AAB signed with the debug key is rejected by Play, and
silently building one wastes a release cycle.

## Local setup

1. Create or obtain the upload keystore.
2. Create `android/key.properties` (gitignored):

   ```properties
   storeFile=../upload-keystore.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

   `storeFile` is resolved relative to `android/app/`, so `../upload-keystore.jks`
   means `android/upload-keystore.jks`.
3. Run `flutter build appbundle --release`.

`android/keystore.properties` and `android/local.properties` are also read, and
the same values can come from `KEYSTORE_PATH`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`
and `KEY_PASSWORD` (or `storeFile`, `storePassword`, `keyAlias`, `keyPassword`)
environment variables for CI.

## CI

There is no automated release workflow yet. `.github/workflows/ci.yml` is the
only workflow: it runs `flutter analyze` and `flutter test` on `main` and on pull
requests, never builds Android and never signs anything. Release builds are made
locally, or on a machine that holds the keystore, from a git tag.

The signing checks that exist today live in the Gradle build:

- `bundleRelease` and `assembleRelease` fail before the build starts when
  `storeFile`, `storePassword`, `keyAlias` or `keyPassword` is missing.
- They also fail with the resolved path when the configured `storeFile` does not
  exist, so a wrong or relative path names the file instead of surfacing as an
  opaque signing error.

A CI release workflow that restores the keystore from a secret is not built yet.
When one is added it needs the four signing values as secrets, and this section
has to be replaced with its actual job and secret names.

## Shrinking

Release builds enable `minifyEnabled` and `shrinkResources` (R8). If a release
build crashes after shrinking, add a keep rule to `android/app/proguard-rules.pro`
and verify the build again.
