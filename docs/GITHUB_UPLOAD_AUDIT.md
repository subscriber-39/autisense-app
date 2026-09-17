# Build 7 source upload audit

Date: 2026-09-17. Target: private `subscriber-39/autisense-app`, branch `main`.
Version: `0.9.0+7`. No application logic, model bytes or Firebase rules changed
during this upload preparation. This is client-review source, not a claim of
production readiness or clinical diagnostic accuracy.

## Secrets and excluded files

The candidate source and then the exact Git index were scanned for the local
Maps Demo Key, Google API-key literals, private-key blocks, service-account
credentials, GitHub/AWS/Slack/Stripe/OpenAI/OAuth token patterns, JWTs and
credential-bearing URLs. Quoted password/token/secret assignments were also
reviewed; remaining password-related matches were UI translations/validation
messages or isolated fake-auth tests. No local Maps key or private credential
was found in the source to commit. Secret values were not printed in the audit.
This is a source-content audit, not a verification of cloud-side key restrictions.

The only Google API-key literals are the generated Firebase client settings in
`lib/firebase_options.dart` and `android/app/google-services.json`. These identify
the Firebase project/apps; they are not service-account/private keys and are
different from the ignored Maps Demo Key. They remain present to preserve the
working Firebase integration. See the official [Firebase API-key guidance](https://firebase.google.com/docs/projects/api-keys)
for public client configuration, API restrictions and backend authorization.

Root ignore rules cover `.env*`, `local.properties`, `key.properties`, keystores,
private-key/service-account filename patterns, signing certificate/key files,
build directories, node modules and APK/AAB packages. Local runtime logs and
reliability JSONL output are excluded. Path probes verify these exclusions even
where a particular private file does not currently exist. Ignoring names is
supplemented by content scanning, including service-account/private-key content
stored under an unexpected filename.

## Required model source assets

All four files are normal Git source assets, not Git LFS pointers or generated
build artifacts. Each is 117,488 bytes and matches the verified Build 7 artifact.

| File under `assets/models/ml/` | SHA-256 |
| --- | --- |
| `social_xgboost.tflite` | `251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f` |
| `speech_xgboost.tflite` | `734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321` |
| `cognitive_xgboost.tflite` | `fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124` |
| `motor_xgboost.tflite` | `63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312` |

## Validation

- `flutter analyze`: no issues.
- `flutter test`: 384 passed.
- Intended commit message: `AutiSense Build 7 - questionnaire ML integration`.
- A push must use normal non-force Git behavior. Repository privacy/access and
  advertised refs must be checked before upload; unexpected history must not be
  overwritten. Push status is reported separately from this local audit.
