import 'package:flutter/services.dart';

import 'menu.dart';
import 'theme.dart';

/// Champ de texte de la charte, avec son propre menu de clic droit.
class FluxField extends StatelessWidget {
  const FluxField({super.key, required this.controller, this.label, this.placeholder, this.icon, this.focusNode, this.onChanged, this.onSubmitted, this.error, this.suffix, this.maxLines = 1, this.enabled = true, this.autofocus = false, this.big = false, this.keyboard});
  final TextEditingController controller;
  final String? label, placeholder, error;
  final IconData? icon;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged, onSubmitted;
  final Widget? suffix;
  final int maxLines;
  final bool enabled, autofocus, big;
  final TextInputType? keyboard;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    OutlineInputBorder line(Color color, [double w = 1]) => OutlineInputBorder(borderRadius: big ? BorderRadius.circular(13) : Radii.control, borderSide: BorderSide(color: color, width: w));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: ExcludeSemantics(child: Text(label!, style: context.t.label))),
      Semantics(
        label: label ?? placeholder,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          autofocus: autofocus,
          maxLines: maxLines,
          keyboardType: keyboard,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          autocorrect: false,
          enableSuggestions: false,
          style: context.t.base.copyWith(fontSize: big ? 16 : 14.5),
          cursorWidth: 1.5,
          contextMenuBuilder: _menu,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.card,
            hoverColor: Colors.transparent,
            hintText: placeholder,
            hintStyle: context.t.base.copyWith(fontSize: big ? 16 : 14.5, color: c.body.withValues(alpha: 0.75)),
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: big ? 17 : 12.5),
            prefixIcon: icon == null ? null : Padding(padding: const EdgeInsets.only(left: 14, right: 9), child: Icon(icon, size: big ? 19 : 16, color: c.body)),
            prefixIconConstraints: const BoxConstraints(),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(),
            errorText: error,
            errorMaxLines: 3,
            errorStyle: context.t.small.copyWith(color: c.danger),
            enabledBorder: line(c.hairline),
            disabledBorder: line(c.hairline.withValues(alpha: 0.5)),
            focusedBorder: line(c.primary, 2),
            errorBorder: line(c.danger),
            focusedErrorBorder: line(c.danger, 2),
          ),
        ),
      ),
    ]);
  }

  static Widget _menu(BuildContext context, EditableTextState state) {
    // Le menu Flutter attend un widget : on ouvre le nôtre et on n'affiche rien ici.
    final at = state.contextMenuAnchors.primaryAnchor;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!state.mounted) return;
      ContextMenuController.removeAny();
      final v = state.textEditingValue, picked = !v.selection.isCollapsed && v.selection.isValid;
      const by = SelectionChangedCause.toolbar;
      showFluxMenu(state.context, at, [
        MenuAction('Couper', LucideIcons.scissors, picked ? () => state.cutSelection(by) : null, shortcut: 'Ctrl + X'),
        MenuAction('Copier', LucideIcons.copy, picked ? () => state.copySelection(by) : null, shortcut: 'Ctrl + C'),
        MenuAction('Coller', LucideIcons.clipboardPaste, () => state.pasteText(by), shortcut: 'Ctrl + V'),
        const MenuSeparator(),
        MenuAction('Tout sélectionner', LucideIcons.textSelect, v.text.isEmpty ? null : () => state.selectAll(by), shortcut: 'Ctrl + A'),
      ]);
    });
    return const SizedBox.shrink();
  }
}

/// Copie un texte dans le presse-papiers.
Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));
