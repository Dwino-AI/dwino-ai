// Local_TTS reads a number that ends a sentence wrongly: "This is 1." is spoken as "This is one thousand", the final
// dot taken for a thousands separator. The number is written out in words before the text reaches the voice. Pure Dart.
import 'package:number_to_words_english/number_to_words_english.dart';

/// A whole number (with optional thousands commas) that is the last word of the text, followed only by sentence
/// punctuation and closing quotes or brackets. A number glued to a decimal point or comma on its left (`3.14.`) is not
/// matched.
final RegExp _endingNumber = RegExp(r'(?<![\w.,])(\d{1,3}(?:,\d{3})+|\d+)(?=["”’)\]]*[.!?]+["”’)\]]*\s*$)');

/// The largest number written out in words. A longer digit string is left as it is.
const int _maxDigits = 15;

/// [text] with the whole number that ends it written in English words, or [text] itself when it does not end with one.
String spellEndingNumber(String text) {
  final match = _endingNumber.firstMatch(text);
  if (match == null) return text;
  final digits = match.group(1)!.replaceAll(',', '');
  if (digits.length > _maxDigits) return text;
  final words = NumberToWordsEnglish.convert(int.parse(digits));
  return text.replaceRange(match.start, match.end, words);
}
