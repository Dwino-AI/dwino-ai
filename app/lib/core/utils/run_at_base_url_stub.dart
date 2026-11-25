/// Native platforms resolve package assets without the page URL, so [open] runs directly.
Future<T> runAtBaseUrl<T>(Future<T> Function() open) => open();
