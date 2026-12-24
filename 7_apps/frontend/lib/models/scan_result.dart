import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum Eye { left, right }

/// One scan + the model's answer.
class ScanResult {
  final String id; // Firestore document id ('' until saved)
  final Eye eye;
  final DateTime date;
  final int grade; // 0..4
  final double confidence; // 0..1
  final String quality; // 'good' | 'fair' | 'poor'
  final String? imagePath; // local file on the phone that took the photo

  /// What the model said. [grade] is the final grade, which the doctor
  /// may have changed. If they differ, the doctor corrected the model.
  final int aiGrade;
  final String? note; // doctor's note, shown to the patient
  final String? doctorId;
  final String? doctorName;

  /// Which model answered, e.g. 'mock-0.1' or 'v1'.
  final String? modelVersion;

  /// The model's confidence for each grade 0..4 (empty on old scans).
  final List<double> probabilities;

  /// The photo as the model saw it and the explanation heatmap, as PNG.
  /// Only there right after the analysis: they are not saved.
  final Uint8List? analysedImage;
  final Uint8List? heatmap;

  const ScanResult({
    required this.id,
    required this.eye,
    required this.date,
    required this.grade,
    required this.confidence,
    this.quality = 'good',
    this.imagePath,
    int? aiGrade,
    this.note,
    this.doctorId,
    this.doctorName,
    this.modelVersion,
    this.probabilities = const [],
    this.analysedImage,
    this.heatmap,
  }) : aiGrade = aiGrade ?? grade;

  Severity get severity => Severity.of(grade);
  bool get corrected => grade != aiGrade;

  /// The grade is made up, not from a trained model. Scans saved before the
  /// model service was connected have no version, and were all made up too.
  bool get isDemo => modelVersion == null || modelVersion!.startsWith('mock');

  ScanResult copyWith({
    String? id,
    int? grade,
    String? note,
    String? doctorId,
    String? doctorName,
  }) =>
      ScanResult(
        id: id ?? this.id,
        eye: eye,
        date: date,
        grade: grade ?? this.grade,
        confidence: confidence,
        quality: quality,
        imagePath: imagePath,
        aiGrade: aiGrade,
        note: note ?? this.note,
        doctorId: doctorId ?? this.doctorId,
        doctorName: doctorName ?? this.doctorName,
        modelVersion: modelVersion,
        probabilities: probabilities,
        analysedImage: analysedImage,
        heatmap: heatmap,
      );

  /// Build from the model service's answer for a usable photo
  /// (see ApiService for the contract).
  factory ScanResult.fromJson(
    Map<String, dynamic> json, {
    required Eye eye,
    String? imagePath,
  }) {
    final probabilities = [
      for (final p in json['probabilities'] as List) (p as num).toDouble(),
    ];
    Uint8List? png(String key) {
      final text = json[key] as String?;
      return text == null ? null : base64Decode(text);
    }

    return ScanResult(
      id: '',
      eye: eye,
      date: DateTime.now(),
      grade: (json['grade'] as num).toInt().clamp(0, 4),
      confidence: probabilities.reduce(max),
      // The service refuses bad photos, so one that got a grade is good
      quality: 'good',
      imagePath: imagePath,
      modelVersion: json['model_version'] as String?,
      probabilities: probabilities,
      analysedImage: png('image_png'),
      heatmap: png('heatmap_png'),
    );
  }

  // ---------- Firestore ----------

  /// What gets written to users/{uid}/scans/{id}.
  Map<String, dynamic> toMap() => {
        'eye': eye.name, // 'left' | 'right'
        'date': Timestamp.fromDate(date),
        'grade': grade,
        'confidence': confidence,
        'quality': quality,
        'imagePath': imagePath,
        'aiGrade': aiGrade,
        'note': note,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'modelVersion': modelVersion,
        'probabilities': probabilities,
      };

  /// Read back from a Firestore document.
  factory ScanResult.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final grade = ((d['grade'] as num?) ?? 0).toInt().clamp(0, 4);
    return ScanResult(
      id: doc.id,
      eye: d['eye'] == 'right' ? Eye.right : Eye.left,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      grade: grade,
      confidence: ((d['confidence'] as num?) ?? 0).toDouble(),
      quality: (d['quality'] as String?) ?? 'good',
      imagePath: d['imagePath'] as String?,
      aiGrade: ((d['aiGrade'] as num?) ?? grade).toInt().clamp(0, 4),
      note: d['note'] as String?,
      doctorId: d['doctorId'] as String?,
      doctorName: d['doctorName'] as String?,
      modelVersion: d['modelVersion'] as String?,
      probabilities: [
        for (final p in (d['probabilities'] as List?) ?? const []) (p as num).toDouble(),
      ],
    );
  }
}

/// Colors for each diabetic retinopathy grade.
class Severity {
  final int grade;
  final Color bar; // scale bar color
  final Color ink; // text / icon color
  final Color soft; // soft background
  const Severity(this.grade, this.bar, this.ink, this.soft);

  static const all = [
    Severity(0, Color(0xFF1F7A4D), Color(0xFF1F6B45), Color(0xFFE6F4EC)),
    Severity(1, Color(0xFFD99A1E), Color(0xFF8A5300), Color(0xFFFFF4E5)),
    Severity(2, Color(0xFFD9661A), Color(0xFF9A3F0A), Color(0xFFFDEDE3)),
    Severity(3, Color(0xFFC0362C), Color(0xFFA1241B), Color(0xFFFCE8E6)),
    Severity(4, Color(0xFF7A1E3A), Color(0xFF7A1E3A), Color(0xFFF7E6EB)),
  ];

  static Severity of(int g) => all[g.clamp(0, 4)];

  String get labelKey => 'sev$grade';
  String get shortKey => 'sev${grade}_short';
  String get adviceKey => 'adv$grade';
}
