/// A patient record (table `patients`, migration 20261114110000_patients).
class Patient {
  const Patient({
    required this.id,
    required this.fullName,
    this.sex,
    this.birthDate,
    this.heightCm,
    this.goal,
    this.phone,
    this.notes,
    this.createdAt,
  });

  factory Patient.fromMap(Map<String, dynamic> map) => Patient(
    id: map['id'] as String,
    fullName: map['full_name'] as String? ?? '',
    sex: PatientSex.parse(map['sex'] as String?),
    birthDate: map['birth_date'] == null
        ? null
        : DateTime.tryParse(map['birth_date'] as String),
    heightCm: (map['height_cm'] as num?)?.toDouble(),
    goal: PatientGoal.parse(map['goal'] as String?),
    phone: map['phone'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] == null
        ? null
        : DateTime.tryParse(map['created_at'] as String),
  );

  final String id;
  final String fullName;
  final PatientSex? sex;
  final DateTime? birthDate;
  final double? heightCm;
  final PatientGoal? goal;
  final String? phone;
  final String? notes;
  final DateTime? createdAt;

  /// Whole years on [today].
  int? ageOn(DateTime today) {
    final b = birthDate;
    if (b == null) return null;
    var years = today.year - b.year;
    if (today.month < b.month ||
        (today.month == b.month && today.day < b.day)) {
      years--;
    }
    return years;
  }

  Map<String, dynamic> toInsertMap() => {
    'full_name': fullName.trim(),
    'sex': sex?.value,
    'birth_date': birthDate == null
        ? null
        : '${birthDate!.year.toString().padLeft(4, '0')}-'
              '${birthDate!.month.toString().padLeft(2, '0')}-'
              '${birthDate!.day.toString().padLeft(2, '0')}',
    'height_cm': heightCm,
    'goal': goal?.value,
    'phone': phone,
    'notes': notes,
  };
}

enum PatientSex {
  male('male', 'ذكر'),
  female('female', 'أنثى');

  const PatientSex(this.value, this.labelAr);
  final String value;
  final String labelAr;

  static PatientSex? parse(String? v) =>
      values.where((s) => s.value == v).firstOrNull;
}

/// The patient's aim, shown as their tag in lists.
enum PatientGoal {
  lose('lose', 'نزول الوزن'),
  maintain('maintain', 'ثبات الوزن'),
  gain('gain', 'زيادة الوزن'),
  other('other', 'هدف آخر');

  const PatientGoal(this.value, this.labelAr);
  final String value;
  final String labelAr;

  static PatientGoal? parse(String? v) =>
      values.where((g) => g.value == v).firstOrNull;
}
