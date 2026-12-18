import 'dart:async';
import 'dart:collection';

import 'package:uuid/uuid.dart';

import '../api/ad_api_client.dart';
import '../api/ad_api_exception.dart';
import '../auth/ad_session_manager.dart';
import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../models/ad_tracking_event.dart';

/// Bounded, retry-capable event queue preserving `event_uuid` and `slot_id`.
class AdTrackingQueue {
  AdTrackingQueue({
    required this.apiClient,
    required this.sessionManager,
    required this.videoId,
    this.maxRetries = 3,
    this.maxQueueSize = 200,
    this.retryBaseDelay = const Duration(milliseconds: 200),
    Uuid? uuid,
    DateTime Function()? clock,
  })  : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AdApiClient apiClient;
  final AdSessionManager sessionManager;
  final String videoId;
  final int maxRetries;
  final int maxQueueSize;
  final Duration retryBaseDelay;
  final Uuid _uuid;
  final DateTime Function() _clock;

  final Queue<AdTrackingEvent> _pending = Queue<AdTrackingEvent>();
  String? _manifestToken;
  bool _disposed = false;
  Future<TrackingBatchResult>? _activeFlush;

  int get pendingCount => _pending.length;

  void setManifestToken(String token) {
    _manifestToken = token;
  }

  /// Enqueues a tracking event with a unique `event_uuid`.
  AdTrackingEvent enqueue({
    required AdItem ad,
    required AdEventType eventType,
    int playbackPositionSeconds = 0,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) {
    final event = AdTrackingEvent(
      eventUuid: _uuid.v4(),
      slotId: ad.slotId,
      placementId: ad.placementId,
      campaignUuid: ad.campaignUuid,
      creativeUuid: ad.creativeUuid,
      videoId: videoId,
      eventType: eventType,
      playbackPositionSeconds: playbackPositionSeconds,
      rewardOpportunityId: ad.rewardOpportunityId,
      occurredAt: _clock(),
      metadata: metadata,
    );

    if (!_disposed) {
      while (_pending.length >= maxQueueSize) {
        _pending.removeFirst();
      }
      _pending.addLast(event);
    }
    return event;
  }

  /// Flushes pending events in batches of up to 50 (Laravel max:50).
  Future<TrackingBatchResult> flush() async {
    if (_disposed || _pending.isEmpty || _manifestToken == null) {
      return const TrackingBatchResult(
        accepted: 0,
        duplicatesIgnored: 0,
        rejected: 0,
      );
    }

    final inFlight = _activeFlush;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _performFlush().whenComplete(() {
      _activeFlush = null;
    });
    _activeFlush = future;
    return future;
  }

  Future<TrackingBatchResult> _performFlush() async {
    var totalAccepted = 0;
    var totalDuplicates = 0;
    var totalRejected = 0;

    while (_pending.isNotEmpty && !_disposed) {
      final token = _manifestToken;
      if (token == null) break;

      final batch = <AdTrackingEvent>[];
      while (_pending.isNotEmpty && batch.length < 50) {
        batch.add(_pending.removeFirst());
      }

      final result = await _sendBatchWithRetry(token, batch);
      if (result == null) {
        // Transient failure exhausted retries; re-queue boundedly if space permits
        for (final item in batch.reversed) {
          if (_pending.length < maxQueueSize) {
            _pending.addFirst(item);
          }
        }
        break;
      }

      totalAccepted += result.accepted;
      totalDuplicates += result.duplicatesIgnored;
      totalRejected += result.rejected;
    }

    return TrackingBatchResult(
      accepted: totalAccepted,
      duplicatesIgnored: totalDuplicates,
      rejected: totalRejected,
    );
  }

  Future<TrackingBatchResult?> _sendBatchWithRetry(
    String manifestToken,
    List<AdTrackingEvent> batch,
  ) async {
    var attempt = 0;
    var refreshedSession = false;

    while (true) {
      if (_disposed) return null;
      try {
        final session = await sessionManager.ensureValidSession();
        return await apiClient.submitEvents(
          sessionToken: session.sessionToken,
          manifestToken: manifestToken,
          events: batch,
        );
      } on AdApiException catch (error) {
        if (error.isUnauthorized && !refreshedSession) {
          refreshedSession = true;
          sessionManager.invalidate();
          await sessionManager.ensureValidSession(forceRefresh: true);
          continue;
        }

        if (!error.isTransient || attempt >= maxRetries) {
          return error.isTransient
              ? null
              : TrackingBatchResult(
                  accepted: 0,
                  duplicatesIgnored: 0,
                  rejected: batch.length,
                );
        }

        attempt++;
        final delay = retryBaseDelay * (1 << (attempt - 1));
        await Future<void>.delayed(delay);
      }
    }
  }

  /// Submits a single high-integrity event (e.g. reward_granted) in its own
  /// dedicated batch after flushing prior events, returning the exact server result.
  Future<TrackingBatchResult> submitSingleDirect({
    required AdItem ad,
    required AdEventType eventType,
    int playbackPositionSeconds = 0,
  }) async {
    if (_disposed || _manifestToken == null) {
      return const TrackingBatchResult(
          accepted: 0, duplicatesIgnored: 0, rejected: 1);
    }

    await flush();
    final event = AdTrackingEvent(
      eventUuid: _uuid.v4(),
      slotId: ad.slotId,
      placementId: ad.placementId,
      campaignUuid: ad.campaignUuid,
      creativeUuid: ad.creativeUuid,
      videoId: videoId,
      eventType: eventType,
      playbackPositionSeconds: playbackPositionSeconds,
      rewardOpportunityId: ad.rewardOpportunityId,
      occurredAt: _clock(),
    );

    final result = await _sendBatchWithRetry(_manifestToken!, [event]);
    return result ??
        const TrackingBatchResult(
            accepted: 0, duplicatesIgnored: 0, rejected: 1);
  }

  void dispose() {
    _disposed = true;
    _pending.clear();
  }
}
