// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

final Set<String> _registeredViews = <String>{};

Widget buildPlatformLeafletMap({
  required String viewId,
  required String htmlContent,
}) {
  if (!_registeredViews.contains(viewId)) {
    _registeredViews.add(viewId);
    ui_web.platformViewRegistry.registerViewFactory(
      viewId,
      (int _) {
        final iframe = html.IFrameElement()
          ..srcdoc = htmlContent
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..setAttribute(
            'sandbox',
            'allow-scripts allow-same-origin allow-popups',
          );
        return iframe;
      },
    );
  }
  return HtmlElementView(viewType: viewId);
}
