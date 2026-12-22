import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart' show prefs;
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

/// The review prompt shows on delivered orders without a review until sent or dismissed.
bool wantsReview(Order o, Set<String> dismissed) =>
    o.status == OrderStatus.delivered && o.review == null && !dismissed.contains(o.id);

/// The "I received my order" button shows while the order is on its way, and
/// for a day after the admin marked it delivered if the customer hasn't confirmed.
bool canConfirmReceived(Order o) {
  if (o.confirmedByCustomer) return false;
  if (o.status == OrderStatus.outForDelivery) return true;
  final at = o.deliveredAt;
  return o.status == OrderStatus.delivered && at != null && DateTime.now().difference(at).inHours < 24;
}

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
