class BranchWiseStudentModel {
  final String? studentEnrolmentNumber;
  final String studentName;
  final String companyName;
  final String hasAccepted;

  BranchWiseStudentModel({
    this.studentEnrolmentNumber,
    required this.studentName,
    required this.companyName,
    required this.hasAccepted,
  });

  factory BranchWiseStudentModel.fromJson(Map<String, dynamic> _json) {
    return BranchWiseStudentModel(
      studentEnrolmentNumber: _json['studentEnrolmentNumber']?.toString(),
      studentName: _json['studentName'] ?? '',
      companyName: _json['companyName'] ?? '',
      hasAccepted: _json['hasAccepted']?.toString() ?? 'Unknown',
    );
  }
}
