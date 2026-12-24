/// Tolerant readers for decoded JSON: a missing field becomes the zero value,
/// matching how the web client treats absent keys.
typedef Json = Map<String, dynamic>;

extension JsonRead on Map<String, dynamic> {
  String str(String k, [String d = '']) => this[k] as String? ?? d;
  String? strN(String k) => this[k] as String?;
  int integer(String k, [int d = 0]) => (this[k] as num?)?.toInt() ?? d;
  int? integerN(String k) => (this[k] as num?)?.toInt();
  double dbl(String k, [double d = 0]) => (this[k] as num?)?.toDouble() ?? d;
  double? dblN(String k) => (this[k] as num?)?.toDouble();
  bool boolean(String k, [bool d = false]) => this[k] as bool? ?? d;
  bool? booleanN(String k) => this[k] as bool?;
  List<String> strings(String k) => (this[k] as List?)?.cast<String>() ?? const [];
  List<T> list<T>(String k, T Function(Json) f) => listOf(this[k], f);
  T? obj<T>(String k, T Function(Json) f) => this[k] == null ? null : f(this[k] as Json);
}

/// Go encodes an empty slice as null, so null reads as an empty list.
List<T> listOf<T>(Object? v, T Function(Json) f) => [for (final e in (v as List? ?? const [])) f(e as Json)];
