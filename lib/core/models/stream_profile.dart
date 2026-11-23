enum StreamProfileMode {
  preview,
  program;

  String get key => name.toUpperCase();

  static StreamProfileMode fromKey(String key) {
    if (key.toUpperCase() == 'PROGRAM') {
      return StreamProfileMode.program;
    }
    return StreamProfileMode.preview;
  }
}
