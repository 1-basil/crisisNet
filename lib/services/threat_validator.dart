import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/alert_model.dart';

/// Validation result with detailed information
class ValidationResult {
  final bool isValid;
  final double credibilityScore; // 0.0 to 1.0
  final String verificationLevel; // unverified, partial, verified, trusted
  final List<String> passedChecks;
  final List<String> failedChecks;
  final Map<String, dynamic> metadata;
  final String? rejectionReason;

  ValidationResult({
    required this.isValid,
    required this.credibilityScore,
    required this.verificationLevel,
    required this.passedChecks,
    required this.failedChecks,
    required this.metadata,
    this.rejectionReason,
  });

  bool get isTrusted => credibilityScore >= 0.8;
  bool get isVerified => credibilityScore >= 0.7;
  bool get isPartiallyVerified => credibilityScore >= 0.4;
}

/// Comprehensive threat validation service
class ThreatValidator {
  static final ThreatValidator _instance = ThreatValidator._internal();
  factory ThreatValidator() => _instance;
  ThreatValidator._internal();

  // Trusted source registry with reliability scores
  static const Map<String, double> _trustedSources = {
    'usgs': 1.0, // US Geological Survey - highest trust
    'gdacs': 0.95, // Global Disaster Alert Coordination System
    'openWeather': 0.85, // OpenWeatherMap
    'authority': 0.9, // Verified government authorities
    'manual': 0.6, // Manual alerts - requires additional verification
    'meshRelay': 0.5, // Mesh network relayed - trust decreases with hops
  };

  // Alert history for anomaly detection
  final List<DisasterAlert> _recentAlerts = [];
  final int _maxHistorySize = 100;
  // Separate hash set for fast O(1) duplicate checking
  final Set<String> _processedHashes = {};

  // Rate limiting tracking
  final Map<String, List<DateTime>> _sourceRateLimits = {};
  final Duration _rateLimitWindow = const Duration(minutes: 5);
  final int _maxAlertsPerWindow = 20;

  /// Main validation method
  Future<ValidationResult> validate(DisasterAlert alert,
      {String? authorityId}) async {
    final List<String> passed = [];
    final List<String> failed = [];
    final Map<String, dynamic> metadata = {};

    double totalScore = 0.0;
    int checkCount = 0;

    // Layer 0: Duplicate Detection (Strict Rejection)
    if (_isDuplicate(alert)) {
      return ValidationResult(
        isValid: false,
        credibilityScore: 0.0,
        verificationLevel: 'unverified',
        passedChecks: [],
        failedChecks: ['Duplicate Alert'],
        metadata: {'duplicate': true},
        rejectionReason: 'Duplicate alert detected',
      );
    }

    // Layer 1: Source Verification (Weight: 40%)
    final sourceCheck = _validateSource(alert);
    if (sourceCheck.isValid) {
      passed.add('Source Verification');
      totalScore += sourceCheck.score * 0.4;
    } else {
      failed.add('Source Verification: ${sourceCheck.reason}');
    }
    checkCount++;
    metadata['sourceScore'] = sourceCheck.score;

    // Layer 2: Data Integrity (Weight: 20%)
    final integrityCheck = _validateDataIntegrity(alert);
    if (integrityCheck.isValid) {
      passed.add('Data Integrity');
      totalScore += integrityCheck.score * 0.2;
    } else {
      failed.add('Data Integrity: ${integrityCheck.reason}');
    }
    checkCount++;
    metadata['integrityScore'] = integrityCheck.score;

    // Layer 3: Geographic Plausibility (Weight: 15%)
    final geoCheck = _validateGeographicPlausibility(alert);
    if (geoCheck.isValid) {
      passed.add('Geographic Plausibility');
      totalScore += geoCheck.score * 0.15;
    } else {
      failed.add('Geographic Plausibility: ${geoCheck.reason}');
    }
    checkCount++;
    metadata['geoScore'] = geoCheck.score;

    // Layer 4: Anomaly Detection (Weight: 15%)
    final anomalyCheck = _detectAnomalies(alert);
    if (anomalyCheck.isValid) {
      passed.add('Anomaly Detection');
      totalScore += anomalyCheck.score * 0.15;
    } else {
      failed.add('Anomaly Detection: ${anomalyCheck.reason}');
    }
    checkCount++;
    metadata['anomalyScore'] = anomalyCheck.score;

    // Layer 5: Authority Verification (Weight: 10% - only for manual alerts)
    if (alert.source == 'manual' || alert.source == 'authority') {
      final authCheck = _validateAuthority(alert, authorityId);
      if (authCheck.isValid) {
        passed.add('Authority Verification');
        totalScore += authCheck.score * 0.1;
      } else {
        failed.add('Authority Verification: ${authCheck.reason}');
      }
      checkCount++;
      metadata['authorityScore'] = authCheck.score;
    } else {
      // Distribute weight to other checks
      totalScore += 0.1;
    }

    // Calculate final credibility score
    final credibilityScore = totalScore.clamp(0.0, 1.0);

    // Determine verification level
    String verificationLevel;
    if (credibilityScore >= 0.8) {
      verificationLevel = 'trusted';
    } else if (credibilityScore >= 0.7) {
      verificationLevel = 'verified';
    } else if (credibilityScore >= 0.4) {
      verificationLevel = 'partial';
    } else {
      verificationLevel = 'unverified';
    }

    // Determine if alert should be accepted
    final isValid = credibilityScore >= 0.4; // Minimum threshold
    final rejectionReason = !isValid
        ? 'Credibility score too low: ${(credibilityScore * 100).toStringAsFixed(1)}%'
        : null;

    // Add to history for anomaly detection
    if (isValid) {
      _addToHistory(alert);
    }

    return ValidationResult(
      isValid: isValid,
      credibilityScore: credibilityScore,
      verificationLevel: verificationLevel,
      passedChecks: passed,
      failedChecks: failed,
      metadata: metadata,
      rejectionReason: rejectionReason,
    );
  }

  /// Validate source authenticity
  _ValidationCheck _validateSource(DisasterAlert alert) {
    final sourceReliability = _trustedSources[alert.source] ?? 0.0;

    if (sourceReliability == 0.0) {
      return _ValidationCheck(
        isValid: false,
        score: 0.0,
        reason: 'Unknown or untrusted source: ${alert.source}',
      );
    }

    // Adjust score for mesh relay based on hop count
    double adjustedScore = sourceReliability;
    if (alert.source == 'meshRelay') {
      // Decrease trust by 10% per hop, minimum 0.2
      adjustedScore = (sourceReliability - (alert.hopCount * 0.1)).clamp(0.2, 1.0);
    }

    // Check rate limiting
    if (_isRateLimited(alert.source)) {
      return _ValidationCheck(
        isValid: false,
        score: adjustedScore * 0.5,
        reason: 'Source exceeds rate limit',
      );
    }

    return _ValidationCheck(
      isValid: true,
      score: adjustedScore,
      reason: null,
    );
  }

  /// Validate data integrity
  _ValidationCheck _validateDataIntegrity(DisasterAlert alert) {
    final List<String> issues = [];
    double score = 1.0;

    // Validate coordinates
    if (alert.latitude < -90 || alert.latitude > 90) {
      issues.add('Invalid latitude');
      score -= 0.3;
    }
    if (alert.longitude < -180 || alert.longitude > 180) {
      issues.add('Invalid longitude');
      score -= 0.3;
    }

    // Validate timestamp
    final now = DateTime.now();
    if (alert.timestamp.isAfter(now.add(const Duration(hours: 1)))) {
      issues.add('Future timestamp');
      score -= 0.2;
    }
    if (alert.timestamp.isBefore(now.subtract(const Duration(days: 30)))) {
      issues.add('Very old timestamp');
      score -= 0.1;
    }

    // Validate severity
    const validSeverities = ['critical', 'high', 'medium', 'low', 'info'];
    if (!validSeverities.contains(alert.severity.toLowerCase())) {
      issues.add('Invalid severity level');
      score -= 0.2;
    }

    // Validate radius
    if (alert.radiusKm <= 0 || alert.radiusKm > 1000) {
      issues.add('Invalid radius');
      score -= 0.1;
    }

    // Check for required fields
    if (alert.title.trim().isEmpty) {
      issues.add('Missing title');
      score -= 0.3;
    }
    if (alert.description.trim().isEmpty) {
      issues.add('Missing description');
      score -= 0.2;
    }

    score = score.clamp(0.0, 1.0);
    return _ValidationCheck(
      isValid: score >= 0.5,
      score: score,
      reason: issues.isEmpty ? null : issues.join(', '),
    );
  }

  /// Validate geographic plausibility
  _ValidationCheck _validateGeographicPlausibility(DisasterAlert alert) {
    double score = 1.0;
    final List<String> issues = [];

    // Check if disaster type makes sense for location
    // For example, tsunamis require coastal areas
    if (alert.alertType == 'tsunami') {
      // In a real implementation, check if coordinates are near coast
      // For now, we'll do a basic check
      if (alert.radiusKm < 10) {
        issues.add('Tsunami with very small radius');
        score -= 0.2;
      }
    }

    // Earthquake magnitude validation
    if (alert.alertType == 'earthquake' && alert.metadata != null) {
      final magnitude = alert.metadata!['magnitude'];
      if (magnitude != null) {
        final mag = magnitude is double ? magnitude : double.tryParse(magnitude.toString()) ?? 0;
        if (mag < 0 || mag > 10) {
          issues.add('Implausible earthquake magnitude');
          score -= 0.5;
        }
      }
    }

    // Check if coordinates are on land/water as appropriate
    // (This would require a geographic database in production)

    score = score.clamp(0.0, 1.0);
    return _ValidationCheck(
      isValid: score >= 0.6,
      score: score,
      reason: issues.isEmpty ? null : issues.join(', '),
    );
  }

  /// Detect anomalies in alert patterns
  _ValidationCheck _detectAnomalies(DisasterAlert alert) {
    double score = 1.0;
    final List<String> issues = [];

    // Check for suspicious burst of alerts
    final recentFromSource = _recentAlerts.where((a) =>
        a.source == alert.source &&
        DateTime.now().difference(a.timestamp) < const Duration(minutes: 10));

    if (recentFromSource.length > 5) {
      score -= 0.3;
      issues.add('Unusual burst of alerts from source');
    }

    // Check for outlier severity
    if (alert.severity == 'critical') {
      // Critical alerts should have substantial metadata
      if (alert.metadata == null || alert.metadata!.isEmpty) {
        score -= 0.2;
        issues.add('Critical alert lacks metadata');
      }
    }

    score = score.clamp(0.0, 1.0);
    return _ValidationCheck(
      isValid: score >= 0.5,
      score: score,
      reason: issues.isEmpty ? null : issues.join(', '),
    );
  }

  /// Validate authority credentials
  _ValidationCheck _validateAuthority(DisasterAlert alert, String? authorityId) {
    if (alert.source != 'manual' && alert.source != 'authority') {
      return _ValidationCheck(isValid: true, score: 1.0, reason: null);
    }

    // In production, verify against database of registered authorities
    if (authorityId == null || authorityId.isEmpty) {
      return _ValidationCheck(
        isValid: false,
        score: 0.3,
        reason: 'No authority credentials provided',
      );
    }

    // Check if authority ID is valid (mock check)
    // In production: query database for authority verification
    final isVerifiedAuthority = authorityId.startsWith('auth_');

    if (!isVerifiedAuthority) {
      return _ValidationCheck(
        isValid: false,
        score: 0.4,
        reason: 'Unverified authority',
      );
    }

    return _ValidationCheck(
      isValid: true,
      score: 1.0,
      reason: null,
    );
  }

  /// Check if source is rate limited
  bool _isRateLimited(String source) {
    final now = DateTime.now();
    final timestamps = _sourceRateLimits[source] ?? [];

    // Remove old timestamps
    timestamps.removeWhere((t) => now.difference(t) > _rateLimitWindow);

    // Check if limit exceeded
    if (timestamps.length >= _maxAlertsPerWindow) {
      return true;
    }

    // Add current timestamp
    timestamps.add(now);
    _sourceRateLimits[source] = timestamps;

    return false;
  }

  /// Check if alert is a duplicate
  bool _isDuplicate(DisasterAlert alert) {
    // Check exact hash match
    if (_processedHashes.contains(alert.contentHash)) {
      return true;
    }

    // Check for very similar alerts (same type, source, and close location/time)
    // This catches duplicates that might have slightly different timestamps or descriptions
    for (final recent in _recentAlerts) {
      if (recent.source == alert.source &&
          recent.alertType == alert.alertType &&
          _isSimilarLocation(recent, alert)) {
        // If within 1 hour, consider it a duplicate update/repeat
        if (alert.timestamp.difference(recent.timestamp).abs() <
            const Duration(hours: 1)) {
          return true;
        }
      }
    }

    return false;
  }

  /// Check if two alerts are from similar locations
  bool _isSimilarLocation(DisasterAlert a, DisasterAlert b) {
    final distance = DisasterAlert.calculateDistance(
      a.latitude,
      a.longitude,
      b.latitude,
      b.longitude,
    );
    return distance < 50; // Within 50km
  }

  /// Add alert to history for anomaly detection
  void _addToHistory(DisasterAlert alert) {
    _recentAlerts.add(alert);
    _processedHashes.add(alert.contentHash);
    
    if (_recentAlerts.length > _maxHistorySize) {
      final removed = _recentAlerts.removeAt(0);
      _processedHashes.remove(removed.contentHash);
    }
  }

  /// Clear validation history (for testing)
  void clearHistory() {
    _recentAlerts.clear();
    _processedHashes.clear();
    _sourceRateLimits.clear();
  }
}

/// Internal validation check result
class _ValidationCheck {
  final bool isValid;
  final double score;
  final String? reason;

  _ValidationCheck({
    required this.isValid,
    required this.score,
    this.reason,
  });
}
