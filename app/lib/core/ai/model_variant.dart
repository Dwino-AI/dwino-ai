/// Where a model runs, as shown to the user (Requirement 31.13). Display only, never used to route a call.
enum ModelVariant {
  cloud,
  onDevice;

  bool get isOnDevice => this == onDevice;
}
