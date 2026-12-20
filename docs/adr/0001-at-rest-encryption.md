# ADR 0001: Encrypted export now, at-rest encryption not yet

- Status: accepted
- Date: 2026-12-10
- Issue: #82

## Context

The Hive boxes are unencrypted (`lib/services/storage_service.dart`, documented in
`ARCHITECTURE.md` section 8). Fox List is positioned on privacy, so a plain `.zip` backup of
Markdown and JSON is the most likely leak: it is the artefact users copy to cloud
storage, email or a chat.

Two separate questions were on the table:

1. Can a backup be protected by a passphrase the user chooses?
2. Should everything at rest be encrypted, keyed by the platform keystore?

## Decision

1. Ship an optional passphrase protected export (`.foxenc`). The default export stays a
   plain, readable zip.
2. Do **not** encrypt the Hive boxes for now. Record the reasoning here and revisit it if
   the threat model changes.

## Encrypted export

- `cryptography` (pure Dart) provides PBKDF2-HMAC-SHA256 and AES-256-GCM. No hand-rolled
  crypto and no platform channel, so the format is unit tested directly.
- The container is one JSON object: `format`, `version`, `kdf`, `iterations`, `salt`,
  `nonce`, `cipherText`, `mac`. The work factor is stored in the header and used on
  decrypt, so raising the default later still opens older files.
- Zip encoding and key derivation run on a worker isolate; the file is written to a
  temporary name and renamed, so a cancelled or failed run leaves no partial file.
- The passphrase is never stored, and the dialog says plainly that a lost passphrase
  means a lost backup.

## Why the boxes stay unencrypted (for now)

- **Key custody is the weak point.** A key in `flutter_secure_storage` is only as durable
  as the platform keystore. A key lost on uninstall, restore-to-new-device, keystore
  corruption or a changed signing key means every note is gone permanently, which is the
  same permanent loss the feature is meant to prevent, just triggered differently.
- **Startup cost is unmeasured on device.** Each record has to be decrypted on open, and
  `StorageService.init` runs before the first frame. This container only gives a JIT
  number for the KDF (about 0.45 s for 120k PBKDF2 iterations), which says nothing about
  Hive's per-record AES cost on a phone, so there is no honest budget yet.
- **Migration is a rewrite.** `hive_ce` encryption changes the box format, so every box
  would need a decrypt-on-open, re-encrypt-with-key migration with a rollback story.
  Plain export already gives users a portable, restorable copy, and an encrypted export
  closes the leak that a backup creates.
- **The device is already locked down.** The Android release manifest sets
  `allowBackup="false"`, and iOS excludes Documents and Application Support from device
  backups, so the boxes are not copied off-device by the OS.

Revisit when: a concrete threat model needs data at rest protected (for example a shared
device); a keystore policy with a tested recovery path exists; and a measured per-record
decrypt cost fits the startup budget.

## Consequences

- Users who care about backup confidentiality get it without a new data-loss mode.
- At-rest data remains readable to anything with filesystem access on an unlocked device.
  That is the documented trade-off, not an oversight.
