import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_import_payload.dart';
import 'package:capitalflow/accounts/presentation/pages/receipt_review_page.dart';
import 'package:capitalflow/core/router/app_router.dart';

class SharedReceiptListener extends StatefulWidget {
  final Widget child;

  const SharedReceiptListener({super.key, required this.child});

  @override
  State<SharedReceiptListener> createState() => _SharedReceiptListenerState();
}

class _SharedReceiptListenerState extends State<SharedReceiptListener> {
  StreamSubscription<List<SharedMediaFile>>? _subscription;
  String? _lastHandledKey;
  bool _isPresentingReceiptReview = false;

  @override
  void initState() {
    super.initState();
    _subscription = ReceiveSharingIntent.instance.getMediaStream().listen(
      _handleIncomingFiles,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initialFiles = await ReceiveSharingIntent.instance
          .getInitialMedia();
      _handleIncomingFiles(initialFiles);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _handleIncomingFiles(List<SharedMediaFile> files) {
    final image = files.cast<SharedMediaFile?>().firstWhere(
      (file) => _isImage(file?.type, file?.path),
      orElse: () => null,
    );
    if (image == null) {
      return;
    }

    final payload = ReceiptImportPayload(
      path: image.path,
      mimeType: image.type.name,
    );
    if (_isPresentingReceiptReview && _lastHandledKey == payload.dedupeKey) {
      return;
    }

    _lastHandledKey = payload.dedupeKey;
    _isPresentingReceiptReview = true;

    ReceiveSharingIntent.instance.reset();
    appRouter
        .push<void>(
          '${ReceiptReviewPage.route}?share=${DateTime.now().microsecondsSinceEpoch}',
          extra: payload,
        )
        .whenComplete(() {
          _isPresentingReceiptReview = false;
          _lastHandledKey = null;
        });
  }

  bool _isImage(SharedMediaType? type, String? path) {
    if (type == SharedMediaType.image) {
      return true;
    }
    if (path == null) {
      return false;
    }
    final lower = path.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.heic');
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
