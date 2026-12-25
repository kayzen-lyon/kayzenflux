import 'controls.dart';
import 'theme.dart';

/// Fenêtre de dialogue de la charte. Échap et clic à l'extérieur la ferment.
Future<T?> showFluxDialog<T>(BuildContext context, WidgetBuilder builder, {double width = 480, bool dismissible = true}) => showGeneralDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierLabel: 'Fermer',
      barrierColor: const Color(0x8C0A121E),
      transitionDuration: context.motion(Motion.base),
      pageBuilder: (context, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                child: Material(
                  color: context.c.card,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: context.c.hairline)),
                  elevation: 24,
                  shadowColor: context.c.shadow,
                  clipBehavior: Clip.antiAlias,
                  child: Builder(builder: builder),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, a, _, child) {
        final curve = CurvedAnimation(parent: a, curve: Motion.curve, reverseCurve: Curves.easeIn);
        return FadeTransition(opacity: curve, child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(curve), child: child));
      },
    );

class DialogBody extends StatelessWidget {
  const DialogBody({super.key, required this.title, this.icon, this.danger = false, required this.child, this.actions = const [], this.scroll = true});
  final String title;
  final IconData? icon;
  final bool danger, scroll;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 14, 4),
        child: Row(children: [
          if (icon != null) ...[
            Container(width: 38, height: 38, decoration: BoxDecoration(color: danger ? c.dangerSoft : c.primarySoft, borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 19, color: danger ? c.danger : c.primary)),
            const SizedBox(width: 13),
          ],
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.t.h3))),
          FluxIconButton(LucideIcons.x, tooltip: 'Fermer', onPressed: () => Navigator.of(context).maybePop()),
        ]),
      ),
      Flexible(child: scroll ? SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 10, 24, 20), child: child) : Padding(padding: const EdgeInsets.fromLTRB(24, 10, 24, 20), child: child)),
      if (actions.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.45), border: Border(top: BorderSide(color: c.hairline))),
          child: Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 8, children: actions),
        ),
    ]);
  }
}

/// Question à deux réponses, avec une case facultative. Renvoie null si l'utilisateur renonce.
Future<bool?> confirm(BuildContext context, {required String title, required String text, required String yes, String no = 'Annuler', bool danger = false, IconData? icon}) => showFluxDialog<bool>(
      context,
      (context) => DialogBody(
        title: title,
        icon: icon ?? (danger ? LucideIcons.triangleAlert : LucideIcons.circleQuestionMark),
        danger: danger,
        actions: [
          FluxButton(no, autofocus: danger, onPressed: () => Navigator.of(context).pop(false)),
          FluxButton(yes, kind: danger ? ButtonKind.danger : ButtonKind.primary, autofocus: !danger, onPressed: () => Navigator.of(context).pop(true)),
        ],
        child: Text(text, style: context.t.base.copyWith(color: context.c.body)),
      ),
    );
