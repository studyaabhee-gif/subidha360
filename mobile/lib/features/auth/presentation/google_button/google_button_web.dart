import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// Google's own sign-in button. Signing in with it arrives on
/// GoogleSignIn.instance.authenticationEvents.
Widget googleWebButton() => web.renderButton(
  configuration: web.GSIButtonConfiguration(
    text: web.GSIButtonText.continueWith,
    shape: web.GSIButtonShape.pill,
    minimumWidth: 300,
  ),
);
