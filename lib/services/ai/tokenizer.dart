/// مُقسّم الكلمات (Tokenizer) الخاص بنموذج الذكاء الاصطناعي multilingual-e5-small.
/// النموذج بيستخدم SentencePiece Unigram (نفس XLM-RoBERTa).
/// القاموس بيتحمل من assets/ai/vocab.tsv (كل سطر: القطعة \t الدرجة) — رقم السطر = رقم القطعة.
library;

import 'dart:math';
import 'dart:typed_data';

class UnigramTokenizer {
  static const int bosId = 0; // <s>
  static const int padId = 1; // <pad>
  static const int eosId = 2; // </s>
  static const int unkId = 3; // <unk>
  static const String _space = '▁'; // ▁

  final Map<String, int> _ids;
  final Float64List _scores;
  final int _maxPieceLen;

  UnigramTokenizer._(this._ids, this._scores, this._maxPieceLen);

  /// بناء التوكنايزر من نص ملف vocab.tsv
  factory UnigramTokenizer.fromTsv(String tsv) {
    final lines = tsv.split('\n');
    final ids = <String, int>{};
    final scores = Float64List(lines.length);
    var maxLen = 1;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final tab = line.lastIndexOf('\t');
      if (tab <= 0) continue;
      final piece = line.substring(0, tab);
      scores[i] = double.tryParse(line.substring(tab + 1)) ?? -20;
      // القطع الخاصة (<s> وغيرها) مش بتتطابق مع النص العادي
      if (i <= unkId) continue;
      ids.putIfAbsent(piece, () => i);
      if (piece.length > maxLen) maxLen = piece.length;
    }
    return UnigramTokenizer._(ids, scores, min(maxLen, 32));
  }

  /// تحويل نص لأرقام: <s> ... </s> بحد أقصى maxTokens.
  List<int> encode(String text, {int maxTokens = 256}) {
    final out = <int>[bosId];
    final words = text.trim().split(RegExp(r'\s+'));
    for (final w in words) {
      if (w.isEmpty) continue;
      out.addAll(_encodeWord('$_space$w'));
      if (out.length >= maxTokens - 1) break;
    }
    if (out.length > maxTokens - 1) out.removeRange(maxTokens - 1, out.length);
    out.add(eosId);
    return out;
  }

  /// أحسن تقسيم للكلمة (Viterbi) حسب درجات القاموس.
  List<int> _encodeWord(String w) {
    final n = w.length;
    const neg = -1e18;
    final best = Float64List(n + 1)..fillRange(0, n + 1, neg);
    final back = Int32List(n + 1)..fillRange(0, n + 1, -1);
    final backId = Int32List(n + 1)..fillRange(0, n + 1, unkId);
    best[0] = 0;
    for (var i = 0; i < n; i++) {
      if (best[i] <= neg) continue;
      var single = false;
      final maxJ = min(n, i + _maxPieceLen);
      for (var j = i + 1; j <= maxJ; j++) {
        final id = _ids[w.substring(i, j)];
        if (id == null) continue;
        if (j == i + 1) single = true;
        final s = best[i] + _scores[id];
        if (s > best[j]) {
          best[j] = s;
          back[j] = i;
          backId[j] = id;
        }
      }
      if (!single) {
        // حرف مش في القاموس
        final s = best[i] - 10;
        if (s > best[i + 1]) {
          best[i + 1] = s;
          back[i + 1] = i;
          backId[i + 1] = unkId;
        }
      }
    }
    final ids = <int>[];
    var k = n;
    while (k > 0) {
      ids.add(backId[k]);
      k = back[k];
    }
    // دمج الـ unk المتتالية زي SentencePiece
    final result = <int>[];
    for (final id in ids.reversed) {
      if (id == unkId && result.isNotEmpty && result.last == unkId) continue;
      result.add(id);
    }
    return result;
  }
}
