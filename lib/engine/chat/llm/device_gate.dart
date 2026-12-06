/// Whether this phone should run the conversation model (task T12). Pure Dart.
library;

/// How well a phone can run the conversation model.
enum PartnerSupport {
  /// Fine.
  recommended,

  /// It works, but replies may take a while.
  maySlow,

  /// It cannot be used.
  notAvailable,
}

/// Below this much memory (MiB) the model is not offered.
const int guidedOnlyBelowMb = 3400;

/// Below this much memory (MiB) the model is offered with a warning.
const int maySlowBelowMb = 6000;

/// The instruction set the conversation model is built for.
const String supportedAbi = 'arm64-v8a';

/// The support for a phone with [totalRamMb] of memory. Unknown memory (null, as on
/// a platform that cannot say) is treated as the middle tier: offered with the
/// warning, never recommended blindly.
///
/// A phone whose [abi] is known and is not [supportedAbi] (a 32-bit or x86 phone), or
/// that is not an Android phone ([androidPhone] false: the model is not built for iOS
/// yet), cannot use the model at all, whatever its memory.
PartnerSupport partnerSupportFor(
  int? totalRamMb, {
  String? abi,
  bool androidPhone = true,
}) {
  if (!androidPhone || (abi != null && abi != supportedAbi)) {
    return PartnerSupport.notAvailable;
  }
  if (totalRamMb == null) return PartnerSupport.maySlow;
  if (totalRamMb < guidedOnlyBelowMb) return PartnerSupport.notAvailable;
  if (totalRamMb < maySlowBelowMb) return PartnerSupport.maySlow;
  return PartnerSupport.recommended;
}
