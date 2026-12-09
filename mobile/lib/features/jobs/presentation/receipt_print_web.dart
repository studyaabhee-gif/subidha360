import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get canPrintReceipt => true;

/// Opens the receipt as a plain page in a new tab and starts printing it, so
/// the browser prints real text rather than a picture of the app.
void printReceipt(String html) {
  final blob = web.Blob(
    [utf8.encode(html).toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
  // The new tab has loaded the page by the time anyone could need the link
  // again; a minute is plenty.
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
}
