import 'dart:async';

import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReviewService {
  ReviewService._();
  static final ReviewService instance = ReviewService._();

  static const _lastAttemptKey = 'review_last_attempt_at';
  static const _minimumInterval = Duration(days: 90);

  final InAppReview _review = InAppReview.instance;
  bool _running = false;

  /// Requests a Play review only after the user has reached week 2 or later.
  /// Attempts are spaced by at least 90 days; Play itself decides whether the
  /// review dialog is eligible to appear.
  Future<void> maybeRequestReview({int? currentWeek}) async {
    if (_running || currentWeek == null || currentWeek < 2) return;
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastAttempt = prefs.getInt(_lastAttemptKey);
      final now = DateTime.now();
      if (lastAttempt != null &&
          now.millisecondsSinceEpoch - lastAttempt <
              _minimumInterval.inMilliseconds) {
        return;
      }
      if (!await _review.isAvailable()) return;

      // Let the home screen settle before asking Play to start the review flow.
      await Future<void>.delayed(const Duration(seconds: 4));

      final refreshedPrefs = await SharedPreferences.getInstance();
      final refreshedNow = DateTime.now();
      final refreshedLastAttempt = refreshedPrefs.getInt(_lastAttemptKey);
      if (refreshedLastAttempt != null &&
          refreshedNow.millisecondsSinceEpoch - refreshedLastAttempt <
              _minimumInterval.inMilliseconds) {
        return;
      }

      // The API does not reveal whether the dialog appeared or a review was
      // submitted, so record only the request attempt.
      await refreshedPrefs.setInt(
        _lastAttemptKey,
        refreshedNow.millisecondsSinceEpoch,
      );
      await _review.requestReview();
    } catch (_) {
      // Review prompts are non-critical; never affect app startup or prayer
      // features if Play Store/Play Services are unavailable.
    } finally {
      _running = false;
    }
  }
}
