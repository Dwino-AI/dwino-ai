/// Deterministic Session_Event document identifiers.
///
/// Metadata events use `"{seq:010d}"`, heavy parts use `"{seq:010d}-{part:02d}"`. Zero padding makes the
/// lexicographic order equal to the numeric order, and a retried write of the same event hits the same document.
abstract final class EventId {
  static const int maxSeq = 9999999999;
  static const int maxPart = 99;

  static String meta(int seq) {
    _checkSeq(seq);
    return seq.toString().padLeft(10, '0');
  }

  static String heavy(int seq, int part) {
    _checkSeq(seq);
    if (part < 0 || part > maxPart) throw RangeError.range(part, 0, maxPart, 'part');
    return '${seq.toString().padLeft(10, '0')}-${part.toString().padLeft(2, '0')}';
  }

  /// The id pattern the Security_Rules accept.
  static final RegExp pattern = RegExp(r'^[0-9]{10}(-[0-9]{2})?$');

  /// Parses an id into its sequence number and part (null for metadata events), or null when malformed.
  static ({int seq, int? part})? parse(String id) {
    if (!pattern.hasMatch(id)) return null;
    final seq = int.parse(id.substring(0, 10));
    return (seq: seq, part: id.length > 10 ? int.parse(id.substring(11)) : null);
  }

  static void _checkSeq(int seq) {
    if (seq < 0 || seq > maxSeq) throw RangeError.range(seq, 0, maxSeq, 'seq');
  }
}
