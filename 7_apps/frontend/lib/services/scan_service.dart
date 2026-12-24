import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/scan_result.dart';

/// Saves and reads scans in Firestore.
///
/// Layout:  patients/{pid}/scans/{scanId} = {eye, date, grade, confidence, quality, imagePath}
/// pid is the patient's uid if they have an account, or the id of a
/// profile a doctor created for them (see link_service.dart).
class ScanService {
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _scans(String pid) =>
      _db.collection('patients').doc(pid).collection('scans');

  /// Saves a scan and returns it with its new Firestore id.
  ///
  /// We don't wait for the server: Firestore keeps the write in its local
  /// cache, shows it in the list right away, and uploads it when online.
  static ScanResult save(String pid, ScanResult scan) {
    final ref = _scans(pid).doc(); // new random id
    final saved = scan.copyWith(id: ref.id);
    ref.set(saved.toMap()).catchError((Object e) {
      debugPrint('Saving scan failed: $e');
    });
    return saved;
  }

  /// Live list of the scans, newest first.
  ///
  /// [onlyBy]: a doctor id. Used when the patient chose not to share other
  /// doctors' scans with this doctor: then only the scans this doctor made
  /// can be read, so we must ask for exactly those (the rules refuse a query
  /// that could return anything else). Sorted here instead of in the query,
  /// so Firestore doesn't need an extra index.
  static Stream<List<ScanResult>> watch(String pid, {String? onlyBy}) {
    if (onlyBy == null) {
      return _scans(pid)
          .orderBy('date', descending: true)
          .snapshots()
          .map((snap) => snap.docs.map(ScanResult.fromDoc).toList());
    }
    return _scans(pid).where('doctorId', isEqualTo: onlyBy).snapshots().map((snap) =>
        snap.docs.map(ScanResult.fromDoc).toList()..sort((a, b) => b.date.compareTo(a.date)));
  }

  /// Only the newest scan (null = no scans yet). Used on the doctor's patient list.
  static Stream<ScanResult?> watchLatest(String pid, {String? onlyBy}) {
    if (onlyBy != null) {
      return watch(pid, onlyBy: onlyBy).map((l) => l.isEmpty ? null : l.first);
    }
    return _scans(pid)
        .orderBy('date', descending: true)
        .limit(1)
        .snapshots()
        .map((snap) => snap.docs.isEmpty ? null : ScanResult.fromDoc(snap.docs.first));
  }

  /// Doctor changed the grade or the note of a saved scan.
  static Future<void> update(String pid, ScanResult scan) =>
      _scans(pid).doc(scan.id).update({'grade': scan.grade, 'note': scan.note});

  static Future<void> delete(String pid, String scanId) =>
      _scans(pid).doc(scanId).delete();
}
