// The sqflite_common_ffi_web worker entry point.
// Compiled directly when the package's webdev setup is unavailable.
// ignore: implementation_imports
import 'package:sqflite_common_ffi_web/src/sw/shared_worker.dart';

void main(List<String> args) => mainSharedWorker(args);
