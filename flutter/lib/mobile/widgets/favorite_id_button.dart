import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// Save a local favorite without opening a session or requiring an address book.
class FavoriteIdButton extends StatefulWidget {
  const FavoriteIdButton({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSaved,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSaved;

  @override
  State<FavoriteIdButton> createState() => _FavoriteIdButtonState();
}

class _FavoriteIdButtonState extends State<FavoriteIdButton> {
  // Numeric IDs can be pasted in groups. Do not persist links or server keys.
  static final _idPattern = RegExp(r'^(?:[0-9]{1,16}|[a-zA-Z][\w-]{5,15})$');
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    final raw = widget.controller.text.trim();
    final id = RegExp(r'^[0-9\s]+$').hasMatch(raw) ? trimID(raw) : raw;
    if (!_idPattern.hasMatch(id)) {
      widget.focusNode.requestFocus();
      showToast(translate(id.isEmpty ? 'Remote ID' : 'Invalid ID'));
      return;
    }

    widget.focusNode.unfocus();
    setState(() => _saving = true);
    try {
      final favorites = await bind.mainGetFav();
      final exists = favorites.contains(id);
      if (!exists) {
        await bind.mainStoreFav(favs: [...favorites, id]);
      }
      if (!mounted) return;
      widget.onSaved();
      showToast(translate(exists ? 'Already exists' : 'Successful'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tooltip = translate('Add to Favorites');
    final onPressed = _saving ? null : _save;
    const icon = Icon(Icons.star_border_rounded);
    if (MediaQuery.sizeOf(context).width < 540 ||
        MediaQuery.textScalerOf(context).scale(14) > 18) {
      return IconButton(tooltip: tooltip, onPressed: onPressed, icon: icon);
    }
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(translate('Favorites')),
      ),
    );
  }
}
