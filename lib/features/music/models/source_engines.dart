// ignore_for_file: constant_identifier_names

enum SourceEngine {
  eng_JIS("JISaavn"),
  eng_YTM("YTMusic"),
  eng_YTV("YTVideo");

  final String value;
  const SourceEngine(this.value);
}

Map<SourceEngine, List<String>> sourceEngineCountries = {
  SourceEngine.eng_JIS: ["IN", "NP", "BT", "LK"],
  SourceEngine.eng_YTM: [],
  SourceEngine.eng_YTV: [],
};

Future<List<SourceEngine>> availableSourceEngines() async {
  // Default: return all engines. Can be customized later with DB settings.
  return SourceEngine.values.toList();
}
