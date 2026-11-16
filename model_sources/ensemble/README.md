# Immutable ensemble source evidence

`client-originals/` contains byte-for-byte client-supplied exports. These original
files fail the Android native FlatBuffer verifier. Do not patch, overwrite, or
ship them as accepted models. They are reference evidence outside Flutter assets.

The expected source SHA-256 values are pinned in `tool/ensemble/rebuild.py`.
That script checks the complete source graph and constants, extracts the existing
1024 x 4 FLOAT32 probability table, and uses the official TensorFlow converter
to generate separate candidate files. It performs no training, calibration,
smoothing, or replacement of source probabilities.

The source graph identifies raw Q1-Q10 inputs, fully connected index calculation,
FLOAT32-to-INT32 cast, axis-zero gather, and reshape. Recovered weights and graph
checks must establish the complete input-to-row mapping before conversion.

Run with Python 3.11 and `tool/ensemble/requirements.txt`:

```text
python tool/ensemble/rebuild.py
```

Candidates and desktop parity reports are written to
`.dart_tool/ensemble-rebuild/candidates/`. Desktop and Android source-parity gates
must both pass before application activation or final artifact promotion.

Source ownership/provenance is supplied by the client. Exact export parity is
not evidence of training accuracy or clinical diagnostic validity.
