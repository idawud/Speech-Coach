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

/// The support for a phone with [totalRamMb] of memory. Unknown memory (null, as on
/// a platform that cannot say) is treated as the middle tier: offered with the
/// warning, never recommended blindly.
PartnerSupport partnerSupportFor(int? totalRamMb) {
  if (totalRamMb == null) return PartnerSupport.maySlow;
  if (totalRamMb < guidedOnlyBelowMb) return PartnerSupport.notAvailable;
  if (totalRamMb < maySlowBelowMb) return PartnerSupport.maySlow;
  return PartnerSupport.recommended;
}
