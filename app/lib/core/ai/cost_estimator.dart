import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// Turns prompts and reported usage into price units (Requirement 10, 52). Pure.
///
/// The unit of each component follows its rate: tokens for `per_million_tokens`, characters for
/// `per_thousand_characters`, milliseconds of audio for `per_second_audio` (see [basisOf]). Estimates use the
/// Remote_Config token ratios by modality, because the hybrid SDK cannot count tokens (design A6); the final cost
/// always comes from the usage the model reports.
class CostEstimator {
  final TokenRatios ratios;
  const CostEstimator(this.ratios);

  int _ceil(double v) => v <= 0 ? 0 : v.ceil();

  int _tokensOfText(int characters) => _ceil(characters / ratios.charactersPerToken);

  /// Estimated input of [request] in the units of [price].
  Usage estimateInput(AiRequest request, ModelPrice price) {
    var textChars = 0, imageTokens = 0, audioMs = 0, videoMs = 0;
    for (final part in request.parts) {
      switch (part) {
        case TextPart(:final text):
          textChars += text.length;
        case ImagePart(:final tiles):
          imageTokens += _ceil(tiles * ratios.imageTokensPerTile);
        case AudioPart(:final duration):
          audioMs += duration.inMilliseconds;
        case VideoPart(:final duration):
          videoMs += duration.inMilliseconds;
        case FunctionCallPart() || FunctionResponsePart():
          break; // AiRequest.parts already turned these into text
      }
    }
    return {
      RateKind.textIn: _units(price, RateKind.textIn, characters: textChars, tokens: _tokensOfText(textChars)),
      RateKind.imageIn: imageTokens,
      RateKind.audioIn: _units(
        price,
        RateKind.audioIn,
        ms: audioMs,
        tokens: _ceil(audioMs / 1000 * ratios.audioTokensPerSecond),
      ),
      // Video tokens include the audio track at the same ratio the model uses for video.
      RateKind.videoIn: _ceil(videoMs / 1000 * ratios.videoTokensPerSecond),
    };
  }

  /// Converts a count to the unit of the rate of [kind]: characters, milliseconds or tokens.
  int _units(ModelPrice price, RateKind kind, {int characters = 0, int ms = 0, required int tokens}) =>
      switch (price.rates[kind]?.unit) {
        PriceUnit.perThousandCharacters => characters,
        PriceUnit.perSecondAudio => ms,
        _ => tokens,
      };

  /// The highest cost of [request] at [price] (Requirement 52.3).
  int maxCost(AiRequest request, ModelEntry model, ModelPrice price, CreditsConfig credits) {
    final input = {...estimateInput(request, price)};
    request.extraOutputEstimate.forEach((k, v) => input[k] = (input[k] ?? 0) + v);
    if (request.audioOutput != null) {
      // A speech request: the output is audio, about as long as the text takes to say (at a slow 12 characters a
      // second, so the estimate errs high).
      final ms = _ceil(inputCharacters(request) / 12 * 1000);
      final unit = price.rates[RateKind.audioOut]?.unit;
      input[RateKind.audioOut] =
          (input[RateKind.audioOut] ?? 0) +
          (unit == PriceUnit.perSecondAudio ? ms : _ceil(ms / 1000 * ratios.audioTokensPerSecond));
    }
    return CreditMath.maxCost(
      inputUsage: input,
      maxOutputTokens: model.maxOutputTokens,
      price: price,
      marginPct: credits.reservationMarginPct,
      capMicro: credits.maxReservationMicro,
    );
  }

  /// The units to bill for a reported [usage]. [inputCharacters] is needed when text input is priced per character.
  Usage billedUsage(ModelUsage usage, ModelPrice price, {required int inputCharacters}) {
    int prompt(Modality m) => (usage.prompt[m] ?? 0) - (usage.cached[m] ?? 0);
    final cachedTotal = usage.cached.values.fold<int>(0, (a, b) => a + b);
    final audioOutTokens = usage.candidates[Modality.audio] ?? 0;
    final audioInTokens = prompt(Modality.audio);
    int msOf(int tokens) => _ceil(tokens / ratios.audioTokensPerSecond * 1000);
    final out = <RateKind, int>{
      RateKind.textIn: price.rates[RateKind.textIn]?.unit == PriceUnit.perThousandCharacters
          ? inputCharacters
          : prompt(Modality.text),
      RateKind.imageIn: prompt(Modality.image),
      RateKind.audioIn: price.rates[RateKind.audioIn]?.unit == PriceUnit.perSecondAudio
          ? msOf(audioInTokens)
          : audioInTokens,
      RateKind.videoIn: prompt(Modality.video),
      RateKind.cachedIn: cachedTotal,
      RateKind.textOut: usage.candidates[Modality.text] ?? 0,
      RateKind.audioOut: price.rates[RateKind.audioOut]?.unit == PriceUnit.perSecondAudio
          ? msOf(audioOutTokens)
          : audioOutTokens,
      RateKind.reasoningOut: usage.thoughts,
    };
    out.updateAll((_, v) => v < 0 ? 0 : v);
    return out;
  }

  /// A stand-in usage for a stream that broke before the model reported usage: the estimated input and the output
  /// received so far. It charges what was delivered and never more than the estimate.
  ModelUsage partialUsage(AiRequest request, ModelPrice price, {required int outputCharacters}) {
    final input = estimateInput(request, price);
    return ModelUsage(
      prompt: {
        Modality.text: _tokensOfText(request.parts.whereType<TextPart>().fold(0, (a, p) => a + p.text.length)),
        Modality.image: input[RateKind.imageIn] ?? 0,
        Modality.video: input[RateKind.videoIn] ?? 0,
        Modality.audio: _ceil(
          request.parts.whereType<AudioPart>().fold<int>(0, (a, p) => a + p.duration.inMilliseconds) /
              1000 *
              ratios.audioTokensPerSecond,
        ),
      },
      candidates: {Modality.text: _tokensOfText(outputCharacters)},
    );
  }

  /// Characters of text input, for per-character prices.
  static int inputCharacters(AiRequest request) =>
      request.parts.whereType<TextPart>().fold(0, (a, p) => a + p.text.length);
}
