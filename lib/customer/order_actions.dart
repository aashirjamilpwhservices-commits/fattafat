import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart' show prefs;
import '../data/catalog_repo.dart' show contactNumberProvider;
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/stars.dart';
import '../widgets/status_chip.dart';
import 'order_alerts.dart';

/// Orders whose review prompt the customer closed with "Not now".
class DismissedReviews extends Notifier<Set<String>> {
  static const _key = 'ff_review_dismissed';

  @override
  Set<String> build() {
    try {
      return (jsonDecode(prefs.getString(_key) ?? '[]') as List).cast<String>().toSet();
    } catch (_) {
      return {};
    }
  }

  void dismiss(String orderId) {
    state = {...state, orderId};
    // Keep the list short: only recent orders can ask for a review.
    prefs.setString(_key, jsonEncode(state.toList().reversed.take(50).toList()));
  }
}

final dismissedReviewsProvider = NotifierProvider<DismissedReviews, Set<String>>(DismissedReviews.new);

/// The review prompt shows on delivered orders without a review until sent or
/// dismissed, once "Did you get it?" is answered or has gone, and never while
/// the customer says the order didn't arrive.
bool wantsReview(Order o, Set<String> dismissed) =>
    o.status == OrderStatus.delivered &&
    o.review == null &&
    !dismissed.contains(o.id) &&
    !o.reportedNotReceived &&
    !asksIfReceived(o);

/// "I received my order" is an optional extra while the order is on its way.
bool canConfirmReceived(Order o) => !o.confirmedByCustomer && o.status == OrderStatus.outForDelivery;

/// After the admin marked it delivered: "Did you get it?" for 24 hours,
/// until the customer answers.
bool asksIfReceived(Order o) {
  final at = o.deliveredAt;
  return o.status == OrderStatus.delivered &&
      !o.confirmedByCustomer &&
      !o.reportedNotReceived &&
      at != null &&
      DateTime.now().difference(at).inHours < 24;
}

/// The card shown on a delivered order: the question, or, after "No", that
/// we are checking.
bool showsDeliveredCheck(Order o) => asksIfReceived(o) || (o.status == OrderStatus.delivered && o.reportedNotReceived);

void _refresh(WidgetRef ref, String orderId) {
  ref.invalidate(ownOrderProvider(orderId));
  ref.invalidate(myOrdersProvider);
}

/// Large button on the customer's own tracking page (never on the public link).
class ReceivedCard extends ConsumerStatefulWidget {
  const ReceivedCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<ReceivedCard> createState() => _ReceivedCardState();
}

class _ReceivedCardState extends ConsumerState<ReceivedCard> {
  bool _busy = false;

  Future<void> _confirm() async {
    final o = widget.order;
    final yes = await AppDialog.confirm(
      context,
      title: S.receivedTitle,
      body: S.receivedBody(formatPrice(o.total)),
      confirmLabel: S.yesReceived,
      cancelLabel: S.notYet,
    );
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    final before = o.status;
    ref.read(orderAlertsProvider.notifier).expect(o.id, OrderStatus.delivered);
    try {
      await ref.read(orderRepoProvider).confirmReceived(o.id);
      if (mounted) AppSnackbar.show(context, S.receivedDone);
    } on OrderActionException {
      ref.read(orderAlertsProvider.notifier).expect(o.id, before);
      if (mounted) AppSnackbar.show(context, S.cannotConfirm);
    } catch (_) {
      ref.read(orderAlertsProvider.notifier).expect(o.id, before);
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      _refresh(ref, o.id);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(S.receivedHelp, style: AppText.body),
        const SizedBox(height: Space.m),
        AppButton(label: S.receivedButton, icon: AppIcons.delivered, loading: _busy, expand: true, onPressed: _confirm),
      ],
    ),
  );
}

/// Cancel order: only while Placed. Asks with an optional reason, calls
/// cancel_my_order, and says so when the admin confirmed it at the same moment.
Future<void> cancelOwnOrder(BuildContext context, WidgetRef ref, Order o) async {
  final reason = await AppDialog.show<String>(context, title: S.cancelOrderTitle, builder: (_) => const _CancelForm());
  if (reason == null || !context.mounted) return;
  final alerts = ref.read(orderAlertsProvider.notifier);
  alerts.expect(o.id, OrderStatus.cancelled);
  try {
    await ref.read(orderRepoProvider).cancelMyOrder(o.id, reason);
    if (context.mounted) AppSnackbar.show(context, S.cancelledDone);
  } on OrderActionException catch (e) {
    alerts.expect(o.id, o.status);
    if (context.mounted) AppSnackbar.show(context, e.code == 'CANNOT_CANCEL' ? S.cannotCancel : S.somethingWrong);
  } catch (_) {
    alerts.expect(o.id, o.status);
    if (context.mounted) AppSnackbar.show(context, S.networkFail);
  } finally {
    _refresh(ref, o.id);
  }
}

/// Optional reason chips, then Keep order and Cancel order. Pops with the
/// reason (empty for none), or null to keep the order.
class _CancelForm extends StatefulWidget {
  const _CancelForm();

  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  String? _reason;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(S.cancelWhy, style: AppText.label),
      const SizedBox(height: Space.s),
      Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final r in S.customerCancelReasons)
            ChoiceChip(
              label: Text(r),
              selected: _reason == r,
              onSelected: (on) => setState(() => _reason = on ? r : null),
            ),
        ],
      ),
      const SizedBox(height: Space.xl),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          AppButton.text(label: S.keepOrder, onPressed: () => Navigator.of(context).pop()),
          AppButton(label: S.cancelOrder, onPressed: () => Navigator.of(context).pop(_reason ?? '')),
        ],
      ),
    ],
  );
}

/// Under an order the customer placed: Cancel order while Placed; after the
/// admin confirmed it, "To cancel, please call us" with Call and WhatsApp.
class CancelOrCall extends ConsumerWidget {
  const CancelOrCall({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(contactNumberProvider);
    if (order.status == OrderStatus.placed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: AppButton.outlined(
          label: S.cancelOrder,
          icon: AppIcons.cancelled,
          onPressed: () => cancelOwnOrder(context, ref, order),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(S.callToCancel, style: AppText.bodySmall),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
            AppButton.tonal(label: S.whatsapp, icon: AppIcons.whatsapp, onPressed: () => whatsappNumber(phone)),
          ],
        ),
      ],
    );
  }
}

/// "Your order was delivered. Did you get it?" Yes confirms it, and the review
/// follows. No asks for an optional note and tells the shop. After that, or if
/// it can't be reported from here, Call and WhatsApp.
class DeliveredCheckCard extends ConsumerStatefulWidget {
  const DeliveredCheckCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<DeliveredCheckCard> createState() => _DeliveredCheckCardState();
}

class _DeliveredCheckCardState extends ConsumerState<DeliveredCheckCard> {
  bool _busy = false;
  bool _cannotReport = false;

  Future<void> _yes() async {
    final o = widget.order;
    setState(() => _busy = true);
    try {
      await ref.read(orderRepoProvider).confirmReceived(o.id);
      if (mounted) AppSnackbar.show(context, S.receivedDone);
    } on OrderActionException {
      if (mounted) AppSnackbar.show(context, S.cannotConfirm);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      _refresh(ref, o.id);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _no() async {
    final o = widget.order;
    final note = await AppDialog.show<String>(context, title: S.notReceivedTitle, builder: (_) => const _NoteForm());
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(orderRepoProvider).reportNotReceived(o.id, note);
    } on OrderActionException catch (e) {
      if (!mounted) return;
      if (e.code == 'CANNOT_REPORT') {
        setState(() => _cannotReport = true);
      } else {
        AppSnackbar.show(context, S.somethingWrong);
      }
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      _refresh(ref, o.id);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(contactNumberProvider);
    final o = widget.order;
    final contact = Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        AppButton(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
        AppButton.tonal(label: S.whatsapp, icon: AppIcons.whatsapp, onPressed: () => whatsappNumber(phone)),
      ],
    );
    if (o.reportedNotReceived || _cannotReport) {
      return AppCard(
        color: AppColors.placedBg,
        borderColor: AppColors.placedBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: IconText(
                icon: o.reportedNotReceived ? AppIcons.rider : AppIcons.call,
                text: o.reportedNotReceived ? S.checkingWithRider : S.callAboutOrder,
              ),
            ),
            const SizedBox(height: Space.m),
            contact,
          ],
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: const Text(S.gotItTitle, style: AppText.itemTitle)),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              AppButton(label: S.yesGotIt, icon: AppIcons.delivered, loading: _busy, onPressed: _yes),
              AppButton.outlined(label: S.noDidntGet, onPressed: _busy ? null : _no),
            ],
          ),
        ],
      ),
    );
  }
}

/// Optional note for "I didn't get it". Pops with the text, empty allowed.
class _NoteForm extends StatefulWidget {
  const _NoteForm();

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(S.notReceivedHelp, style: AppText.body),
      const SizedBox(height: Space.m),
      AppTextField(
        label: S.notReceivedNoteLabel,
        controller: _note,
        optional: true,
        maxLines: 4,
        minLines: 2,
        maxLength: 300,
        autofocus: true,
      ),
      const SizedBox(height: Space.m),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop()),
          AppButton(label: S.sendReport, onPressed: () => Navigator.of(context).pop(_note.text.trim())),
        ],
      ),
    ],
  );
}

/// "How was our service?" with stars and an optional comment. After sending,
/// shows the customer's own review.
class ReviewCard extends ConsumerStatefulWidget {
  const ReviewCard({super.key, required this.order, this.initialRating = 0, this.inDialog = false});
  final Order order;
  final int initialRating;

  /// Inside a dialog: no card or title of its own, and it closes after sending.
  final bool inDialog;

  @override
  ConsumerState<ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends ConsumerState<ReviewCard> {
  late int _rating = widget.initialRating;
  final _comment = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_rating == 0) return setState(() => _error = S.chooseRating);
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(orderRepoProvider).submitReview(widget.order.id, _rating, _comment.text.trim());
      if (mounted) {
        AppSnackbar.show(context, S.reviewThanks);
        if (widget.inDialog) Navigator.of(context).pop();
      }
    } on OrderActionException catch (e) {
      if (mounted) {
        AppSnackbar.show(context, e.code == 'ALREADY_REVIEWED' ? S.alreadyReviewed : S.cannotReview);
      }
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      _refresh(ref, widget.order.id);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.order.review;
    if (r != null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: S.yourReview),
            StarPicker(value: r.rating),
            if ((r.comment ?? '').isNotEmpty) ...[
              const SizedBox(height: Space.s),
              Text(r.comment!, style: AppText.body),
            ],
          ],
        ),
      );
    }
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.inDialog)
          const Padding(
            padding: EdgeInsets.only(bottom: Space.s),
            child: Text(S.rateServiceHelp, style: AppText.bodySmall),
          )
        else
          const SectionHeader(title: S.rateService, subtitle: S.rateServiceHelp),
        StarPicker(
          value: _rating,
          onChanged: (v) => setState(() {
            _rating = v;
            _error = null;
          }),
        ),
        if (_error != null) ...[
          const SizedBox(height: Space.xs),
          Text(_error!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
        ],
        const SizedBox(height: Space.m),
        AppTextField(
          label: S.reviewComment,
          controller: _comment,
          optional: true,
          maxLines: 4,
          minLines: 2,
          maxLength: 500,
        ),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            AppButton(label: S.sendReview, icon: AppIcons.star, loading: _busy, onPressed: _send),
            AppButton.text(
              label: S.notNow,
              onPressed: () {
                ref.read(dismissedReviewsProvider.notifier).dismiss(widget.order.id);
                if (widget.inDialog) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
    return widget.inDialog ? form : AppCard(child: form);
  }
}

/// A short version for lists such as My orders: tapping a star opens the full form.
class ReviewPrompt extends ConsumerWidget {
  const ReviewPrompt({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(S.rateService, style: AppText.label),
      StarPicker(
        value: 0,
        onChanged: (v) => AppDialog.show<void>(
          context,
          title: S.rateService,
          builder: (_) => ReviewCard(order: order, initialRating: v, inDialog: true),
        ),
      ),
    ],
  );
}
