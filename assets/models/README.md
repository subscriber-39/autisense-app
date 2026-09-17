# Model assets

No trained model is included. Do not add empty or fabricated `.tflite` files.

- `questionnaire_model.tflite`: expected location of a supplied and reviewed questionnaire model.
- `model_config.json`: bundled, disabled configuration with unknown values left empty.

The current adapter supports one float32 `[1,40]` input and one float32 `[1,4]` probability-vector output, **only when the supplied model metadata explicitly declares that contract**. These are adapter capabilities, not claims about an absent model. Other contracts require a reviewed adapter implementation; do not alter metadata just to bypass validation.

See `../../AI_MODEL_REQUIREMENTS.md` for the complete contract and release prerequisites. No facial-health model is accepted by this implementation.
