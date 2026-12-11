/// نموذج الذكاء الاصطناعي اللي جوه التطبيق (بيشتغل من غير نت).
/// بيحوّل أي نص (سؤال أو فقرة) لـ "بصمة معنى" من 384 رقم.
/// النصوص اللي معناها قريب بيبقى ليها بصمات قريبة، حتى لو الكلمات مختلفة
/// أو واحدة بالعربي والتانية بالإنجليزي.
/// النموذج: multilingual-e5-small (بيدعم العربي والإنجليزي).
library;

import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'tokenizer.dart';

class Embedder {
  static const int dim = 384;
  static const int maxTokens = 256;
  static const modelAsset = 'assets/ai/model.onnx';
  static const vocabAsset = 'assets/ai/vocab.tsv';

  OrtSession? _session;
  UnigramTokenizer? _tokenizer;
  String? error;

  bool get isReady => _session != null && _tokenizer != null;

  Future<bool> init() async {
    if (isReady) return true;
    try {
      final tsv = await rootBundle.loadString(vocabAsset);
      _tokenizer = await Isolate.run(() => UnigramTokenizer.fromTsv(tsv));
      _session = await OnnxRuntime().createSessionFromAsset(modelAsset);
      return true;
    } catch (e) {
      error = '$e';
      _session = null;
      return false;
    }
  }

  /// بصمات المعنى لمجموعة نصوص. query=true للسؤال، false لفقرات الكتب.
  Future<List<Float32List>> embed(List<String> texts, {bool query = false}) async {
    final session = _session!;
    final tok = _tokenizer!;
    final prefix = query ? 'query: ' : 'passage: ';
    final encoded = [
      for (final t in texts) tok.encode('$prefix$t', maxTokens: maxTokens)
    ];
    final b = encoded.length;
    final l = encoded.map((e) => e.length).reduce(max);

    final ids = Int64List(b * l)..fillRange(0, b * l, UnigramTokenizer.padId);
    final mask = Int64List(b * l);
    for (var i = 0; i < b; i++) {
      final e = encoded[i];
      for (var j = 0; j < e.length; j++) {
        ids[i * l + j] = e[j];
        mask[i * l + j] = 1;
      }
    }

    final inputs = <String, OrtValue>{};
    for (final name in session.inputNames) {
      if (name.contains('input_ids')) {
        inputs[name] = await OrtValue.fromList(ids, [b, l]);
      } else if (name.contains('attention_mask')) {
        inputs[name] = await OrtValue.fromList(mask, [b, l]);
      } else if (name.contains('token_type_ids')) {
        inputs[name] = await OrtValue.fromList(Int64List(b * l), [b, l]);
      }
    }

    Map<String, OrtValue>? outputs;
    try {
      outputs = await session.run(inputs);
      final out = outputs[session.outputNames.first]!;
      final flat = await out.asFlattenedList();
      final result = <Float32List>[];

      if (flat.length == b * dim) {
        // النموذج بيرجّع البصمة جاهزة
        for (var i = 0; i < b; i++) {
          final v = Float32List(dim);
          for (var d = 0; d < dim; d++) {
            v[d] = (flat[i * dim + d] as num).toDouble();
          }
          result.add(_normalize(v));
        }
      } else {
        // متوسط الكلمات (mean pooling) مع تجاهل الحشو
        for (var i = 0; i < b; i++) {
          final v = Float32List(dim);
          var count = 0;
          for (var j = 0; j < l; j++) {
            if (mask[i * l + j] == 0) continue;
            count++;
            final base = (i * l + j) * dim;
            for (var d = 0; d < dim; d++) {
              v[d] += (flat[base + d] as num).toDouble();
            }
          }
          if (count > 0) {
            for (var d = 0; d < dim; d++) {
              v[d] /= count;
            }
          }
          result.add(_normalize(v));
        }
      }
      return result;
    } finally {
      for (final v in inputs.values) {
        await v.dispose();
      }
      if (outputs != null) {
        for (final v in outputs.values) {
          await v.dispose();
        }
      }
    }
  }

  static Float32List _normalize(Float32List v) {
    var s = 0.0;
    for (final x in v) {
      s += x * x;
    }
    final n = sqrt(s);
    if (n > 0) {
      for (var i = 0; i < v.length; i++) {
        v[i] = v[i] / n;
      }
    }
    return v;
  }
}

/// فهرس بصمات المعنى لكل الفقرات (محمّل في الذاكرة للبحث السريع).
class VectorIndex {
  final Int32List ids;
  final Int32List bookIds;
  final Float32List data; // n × dim
  final Map<int, int> _pos;

  VectorIndex(this.ids, this.bookIds, this.data)
      : _pos = {for (var i = 0; i < ids.length; i++) ids[i]: i};

  int get length => ids.length;
  bool get isEmpty => ids.isEmpty;

  double similarity(int passageId, Float32List q) {
    final p = _pos[passageId];
    if (p == null) return 0;
    return _dot(p, q);
  }

  double _dot(int p, Float32List q) {
    final base = p * Embedder.dim;
    var s = 0.0;
    for (var d = 0; d < Embedder.dim; d++) {
      s += data[base + d] * q[d];
    }
    return s;
  }

  /// أقرب الفقرات في المعنى للسؤال.
  List<(int, double)> nearest(Float32List q, {Set<int>? books, int k = 150}) {
    final scored = <(int, double)>[];
    for (var i = 0; i < ids.length; i++) {
      if (books != null && books.isNotEmpty && !books.contains(bookIds[i])) {
        continue;
      }
      scored.add((ids[i], _dot(i, q)));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(k).toList();
  }
}
