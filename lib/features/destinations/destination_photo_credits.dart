import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const destinationPhotoCreditsAsset = 'assets/images/destinations/CREDITS.txt';

class DestinationPhotoCreditsButton extends StatelessWidget {
  const DestinationPhotoCreditsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Photo credits',
    icon: const Icon(Icons.info_outline),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => const _DestinationPhotoCreditsDialog(),
    ),
  );
}

class _DestinationPhotoCreditsDialog extends StatefulWidget {
  const _DestinationPhotoCreditsDialog();

  @override
  State<_DestinationPhotoCreditsDialog> createState() =>
      _DestinationPhotoCreditsDialogState();
}

class _DestinationPhotoCreditsDialogState
    extends State<_DestinationPhotoCreditsDialog> {
  late final _credits = rootBundle.loadString(destinationPhotoCreditsAsset);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Destination photo credits'),
    scrollable: true,
    content: FutureBuilder<String>(
      future: _credits,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Photo credits unavailable.');
        if (!snapshot.hasData) return const LinearProgressIndicator();
        return SelectableText(snapshot.data!);
      },
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}
