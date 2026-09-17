import 'dart:convert';

import 'package:flutter/services.dart';

import '../app_ai_config.dart';
import '../models/ai_errors.dart';
import '../models/ai_model_metadata.dart';

class LoadedQuestionnaireModel {
  const LoadedQuestionnaireModel(this.bytes, this.metadata);
  final Uint8List bytes;
  final AIModelMetadata metadata;
}

class ModelLoader {
  ModelLoader({AssetBundle? bundle}) : bundle = bundle ?? rootBundle;
  final AssetBundle bundle;
  Future<LoadedQuestionnaireModel> load(AppAIConfig config) async {
    late String source;
    try {
      source = await bundle.loadString(config.modelConfigPath);
    } catch (_) {
      throw const ModelNotFoundException();
    }
    late Map<String, dynamic> section;
    try {
      section = Map<String, dynamic>.from(
        (jsonDecode(source) as Map)['questionnaire'] as Map,
      );
    } catch (_) {
      throw const ModelConfigurationException();
    }
    if (section['enabled'] == false) throw const ModelNotFoundException();
    final metadata = AIModelMetadata.fromMap(section);
    late ByteData data;
    try {
      data = await bundle.load(config.questionnaireModelPath);
    } catch (_) {
      throw const ModelNotFoundException();
    }
    if (data.lengthInBytes < 8) throw const ModelConfigurationException();
    // FlatBuffer identifier is only an early corruption check, not validation
    // of a model or its feature semantics. The interpreter still validates it.
    if (String.fromCharCodes(List.generate(4, (i) => data.getUint8(i + 4))) !=
        'TFL3') {
      throw const ModelConfigurationException();
    }
    return LoadedQuestionnaireModel(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      metadata,
    );
  }
}
