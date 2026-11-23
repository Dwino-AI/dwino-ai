import 'dart:io';

/// Resident memory of the app process in bytes.
int? residentSetBytes() => ProcessInfo.currentRss;
